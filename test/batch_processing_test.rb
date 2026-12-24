# frozen_string_literal: true

require "test_helper"

class BatchProcessingTest < Minitest::Test
  TEXTS = ["Apple is looking at buying a startup.", "She visited 3 towns.", "東京 café 👍"].freeze

  def docs
    @docs ||= NLP_SM.pipe(TEXTS)
  end

  # ============================
  # token_table
  # ============================

  def test_token_table_matches_token_methods
    names = %i[text to_s idx i orth lemma lower shape pos tag dep lang whitespace ent_type vector_norm
               head? dep? morph? sent_start? sent_end?] + Spacy::LexicalPredicates.public_instance_methods

    docs.each do |doc|
      table = doc.token_table(*names)
      assert_equal doc.count, table.size
      table.zip(doc.tokens) do |row, token|
        names.zip(row) do |name, value|
          expected = token.public_send(name)
          expected.nil? ? assert_nil(value) : assert_equal(expected, value, "#{token.text} #{name}")
        end
      end
    end
  end

  def test_token_table_morphology_is_a_hash
    doc = docs.first
    expected = doc.map do |token|
      token.morphology(hash: false).split("|").to_h { |feature| feature.split("=", 2) }
    end

    assert_equal expected, doc.token_table(:morphology).flatten(1)
  end

  def test_token_table_without_annotations
    doc = Spacy::Language.new(py_nlp: Spacy::PySpacy.blank("en")).read("Hello world .")

    assert_equal [[true, {}, false], [nil, {}, false], [nil, {}, false]],
                 doc.token_table(:sent_start?, :morphology, :dep?)
  end

  def test_token_table_reads_strings_as_python_attributes
    doc = docs.first
    expected = doc.map { |token| [token.lemma, token.py_token.is_stop, token.head.i, token.head.lemma] }

    assert_equal expected, doc.token_table("lemma_", "is_stop", "head.i", "head.lemma_")
    assert_kind_of Integer, doc.token_table("lemma").first.first
  end

  def test_span_token_table
    span = docs.first[2..4]

    assert_equal span.map { |token| [token.text, token.pos] }, span.token_table(:text, :pos)
  end

  def test_token_table_of_empty_doc
    assert_equal [], NLP_SM.read("").token_table(:text)
  end

  def test_token_table_rejects_unusable_attributes
    doc = docs.first

    assert_raises(ArgumentError) { doc.token_table }
    assert_match(/no_such_name/, assert_raises(ArgumentError) { doc.token_table(:no_such_name) }.message)
    assert_match(/Token values/, assert_raises(ArgumentError) { doc.token_table(:head) }.message)
    assert_raises(ArgumentError) { doc.token_table(:is_ancestor) }
    assert_raises(ArgumentError) { doc.token_table(nil) }
    assert_raises(ArgumentError) { doc.token_table(1) }
  end

  def test_token_table_does_not_call_python_methods
    doc = NLP_SM.read("Hello")
    doc.py_doc.user_data["source"] = "example"

    assert_raises(ArgumentError) { doc.token_table("doc.user_data.clear") }
    assert_equal "example", doc.py_doc.user_data["source"]
  end

  # ============================
  # pipe
  # ============================

  def test_pipe_with_block_yields_docs_in_order
    yielded = []
    result = NLP_SM.pipe(TEXTS) { |doc| yielded << doc }

    assert_nil result
    assert(yielded.all?(Spacy::Doc))
    assert_equal docs.map { |doc| doc.token_table(:text, :pos) }, yielded.map { |doc| doc.token_table(:text, :pos) }
  end

  def test_pipe_with_block_processes_docs_on_demand
    calls = PyCall.eval("[]")
    py_nlp = Spacy::PySpacy.blank("en")
    helpers = PyCall.import_module("types").ModuleType.new("on_demand_helpers")
    PyCall.exec(<<~PYTHON, globals: helpers.__dict__)
      def tokenizer(vocab, calls):
          from spacy.tokens import Doc
          def tokenize(text):
              calls.append(text)
              return Doc(vocab, words=text.split())
          return tokenize
    PYTHON
    py_nlp.tokenizer = helpers.tokenizer(py_nlp.vocab, calls)

    first = nil
    Spacy::Language.new(py_nlp: py_nlp).pipe(%w[a b c d e f], batch_size: 1) do |doc|
      first = doc.text
      break
    end

    assert_equal "a", first.strip
    assert_operator PyCall.len(calls), :<, 6
  end

  def test_block_errors_reach_the_caller
    doc_bin = Spacy::DocBin.new(docs)

    [->(&block) { NLP_SM.pipe(TEXTS, &block) }, ->(&block) { doc_bin.docs(NLP_SM, &block) }].each do |iterate|
      error = assert_raises(PyCall::PyError) { iterate.call { PyCall.eval("next(iter([]))") } }
      assert_equal PyCall.builtins.StopIteration, error.type
      assert_raises(KeyError) { iterate.call { raise KeyError } }
    end
  end

  def test_generator_is_closed_after_break
    helpers = PyCall.import_module("types").ModuleType.new("closing_helpers")
    PyCall.exec(<<~PYTHON, globals: helpers.__dict__)
      closed = []
      def docs(doc):
          try:
              yield doc
              yield doc
          finally:
              closed.append(True)
    PYTHON
    generator = helpers.docs(docs.first.py_doc)

    assert_equal(:done, Spacy.wrap_docs(NLP_SM.py_nlp, generator) { break :done })
    assert_equal 1, PyCall.len(helpers.closed)
  end

  def test_iterators_without_close
    iterate = lambda do |&block|
      iterator = PyCall.builtins.iter(PyCall::List.new(docs.map(&:py_doc)))
      Spacy.wrap_docs(NLP_SM.py_nlp, iterator, &block)
    end
    texts = []

    assert_nil(iterate.call { |doc| texts << doc.text })
    assert_equal TEXTS, texts
    assert_raises(KeyError) { iterate.call { raise KeyError } }
  end

  # ============================
  # DocBin
  # ============================

  def test_doc_bin_round_trip
    bytes = Spacy::DocBin.new(docs).to_bytes
    assert_equal Encoding::BINARY, bytes.encoding

    doc_bin = Spacy::DocBin.from_bytes(bytes)
    assert_equal docs.size, doc_bin.size

    attributes = [:text, :lemma, :pos, :tag, :dep, :ent_type, :morphology, "head.i"]
    restored_docs = doc_bin.docs(NLP_SM)
    assert_equal docs.size, restored_docs.size
    restored_docs.zip(docs) do |restored, original|
      assert_equal original.text, restored.text
      assert_equal original.token_table(*attributes), restored.token_table(*attributes)
      assert_equal original.sents.map(&:text), restored.sents.map(&:text)
      assert_equal original.ents.map(&:label), restored.ents.map(&:label)
    end
  end

  def test_doc_bin_add_and_block
    doc_bin = Spacy::DocBin.new
    assert_equal 0, doc_bin.size
    assert_equal [], doc_bin.docs(NLP_SM)

    doc_bin << docs[0] << docs[1]
    texts = []

    assert_nil(doc_bin.docs(NLP_SM) { |doc| texts << doc.text })
    assert_equal TEXTS.first(2), texts
  end

  def test_doc_bin_stores_user_data_on_request
    doc = NLP_SM.read("Hello")
    doc.py_doc.user_data["source"] = "example"

    { true => "example", false => nil }.each do |store, expected|
      bytes = Spacy::DocBin.new([doc], store_user_data: store).to_bytes
      actual = Spacy::DocBin.from_bytes(bytes).docs(NLP_SM).first.py_doc.user_data.get("source")
      expected.nil? ? assert_nil(actual) : assert_equal(expected, actual)
    end
  end

  def test_doc_bin_keeps_user_data_when_saved_again
    first, second = %w[first second].map do |name|
      NLP_SM.read(name).tap { |doc| doc.py_doc.user_data["source"] = name }
    end
    doc_bin = Spacy::DocBin.from_bytes(Spacy::DocBin.new([first], store_user_data: true).to_bytes)
    doc_bin << second
    restored = Spacy::DocBin.from_bytes(doc_bin.to_bytes).docs(NLP_SM)

    assert_equal(%w[first second], restored.map { |doc| doc.py_doc.user_data["source"] })
  end

  def test_restored_doc_bin_keeps_its_user_data_setting
    doc = NLP_SM.read("Hello")
    doc.py_doc.user_data["source"] = "example"

    [[], [docs[0]]].product([true, false]) do |initial, store|
      doc_bin = Spacy::DocBin.from_bytes(Spacy::DocBin.new(initial, store_user_data: store).to_bytes)
      doc_bin << doc
      restored = Spacy::DocBin.from_bytes(doc_bin.to_bytes).docs(NLP_SM)

      assert_equal initial.size + 1, restored.size
      assert_equal store, restored.last.py_doc.user_data.get("source") == "example"
    end
  end

  def test_doc_bin_is_unchanged_when_adding_fails
    doc_bin = Spacy::DocBin.new([docs[0]], store_user_data: true)
    bad = NLP_SM.read("Hello")
    bad.py_doc.user_data["object"] = PyCall.eval("object()")

    assert_raises(PyCall::PyError) { doc_bin << bad }
    doc_bin << docs[1]
    assert_equal TEXTS.first(2), doc_bin.docs(NLP_SM).map(&:text)
  end
end
