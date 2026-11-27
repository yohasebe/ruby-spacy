# frozen_string_literal: true

require "test_helper"
require "socket"
require "cgi"

NLP_SM = Spacy::Language.new("en_core_web_sm")
# en_core_web_lg is large and may be absent (e.g. partial CI environments);
# tests that depend on it are skipped when the model is not installed.
# Checked with spacy.util.is_package so that load failures of an installed
# model still surface as errors instead of being silently skipped.
NLP_LG = if Spacy::PySpacy.util.is_package("en_core_web_lg")
           Spacy::Language.new("en_core_web_lg")
         end

# rsyntaxtree is a soft dependency (in the :rendering bundler group, which CI
# jobs without the pango/rsvg system libraries exclude). syntax_tree tests
# are skipped when it is unavailable or older than the version syntax_tree needs.
RST_AVAILABLE = begin
  require "rsyntaxtree"
  Gem::Version.new(RSyntaxTree::VERSION) >= Gem::Version.new(Spacy::SyntaxTree::MIN_RSYNTAXTREE)
rescue LoadError
  false
end

# Language models for the syntax_tree multilingual tests. Installed only on
# representative CI jobs; each test is skipped when its model is absent (same
# convention as NLP_LG)
MULTILINGUAL_MODELS = {
  "ja" => "ja_core_news_sm",
  "ru" => "ru_core_news_sm",
  "de" => "de_core_news_sm",
  "zh" => "zh_core_web_sm"
}.freeze

class SpacyTest < Minitest::Test
  def test_that_it_has_a_version_number
    refute_nil ::Spacy::VERSION
  end

  # ============================
  # Doc related methods
  # ============================
  # Tests with a name having a "test_py" prefix uses spaCy methods
  # directly without a ruby wrapper method (hence not defined in ruby-spacy.rb)
  def test_doc_each
    doc = NLP_SM.read("Hello everybody!")
    assert_equal doc.class.name, "Spacy::Doc"
    doc.each do |token|
      assert_equal token.class.name, "Spacy::Token"
    end
  end

  def test_doc_slice
    doc = NLP_SM.read("Give it back! He pleaded.")
    assert_equal doc[0].class.name, "Spacy::Token"
    assert_equal doc[0..].class.name, "Spacy::Span"
    assert_equal doc[0].text, "Give"
    assert_equal doc[-1].text, "."
  end

  def test_doc_span
    doc = NLP_SM.read("Give it back! He pleaded.")
    span1 = doc.span(0, 2)  # like [0, 1, 2, 3].slice(0, 2)
    span2 = doc.span(0..3)  # like [0, 1, 2, 3].slice(0 .. 3)
    span3 = doc[0..3]       # like [0, 1, 2, 3][0 .. 3]
    span4 = doc.span(4...6) # like [0, 1, 2, 3].slice(0 ... 3)
    span5 = span1[0..1]
    assert_equal span1.text, "Give it"
    assert_equal span2.text, "Give it back!"
    assert_equal span3.text, "Give it back!"
    assert_equal span4.text, "He pleaded"
    assert_equal span5.text, "Give it"
  end

  def test_doc_iteration
    doc = NLP_SM.read("Give it back!")
    results = []
    doc.each do |token|
      results << token.text
    end
    assert_equal results, ["Give", "it", "back", "!"]
  end

  def test_doc_len
    doc = NLP_SM.read("Give it back!")
    assert_equal doc.count, 4
    assert_equal doc.length, 4
    assert_equal doc.size, 4
    assert_equal doc.len, 4
  end

  def test_doc_py_char_span
    doc = NLP_SM.read("I like New York")
    span = doc.char_span(7, 15, "GPE")
    assert_equal span.text, "New York"
    assert_equal span.label_, "GPE"
  end

  def test_doc_similarity
    skip "en_core_web_lg not installed" unless NLP_LG

    apples = NLP_LG.read("I like apples")
    oranges = NLP_LG.read("I like oranges")
    apples_oranges = apples.similarity(oranges)
    oranges_apples = oranges.similarity(apples)
    assert_equal apples_oranges, oranges_apples
  end

  def test_doc_retokenize
    doc = NLP_SM.read("I like David Bowie")
    attrs = { LEMMA: "David Bowie" }
    doc.retokenize(2, 4, attrs)
    assert_equal doc[2].text, "David Bowie"
    assert_equal doc[2].lemma, "David Bowie"
  end

  def test_doc_retokenize_split
    doc = NLP_SM.read("I live in NewYork")
    pos_in_doc = 3
    head_pos_in_split = 1
    ancestor_pos = 2
    attributes = { POS: %w[PROPN PROPN],
                   DEP: %w[pobj compound] }
    doc.retokenize_split(pos_in_doc, %w[New York], head_pos_in_split, ancestor_pos, attributes)
    assert_equal doc.tokens.collect(&:text).join(" "), "I live in New York"
    assert_equal doc.tokens[3].head.text, "York"
    assert_equal doc.tokens[4].head.text, "in"
  end

  def test_doc_noun_chunks
    doc = NLP_SM.read("A phrase with another phrase occurs.")
    chunks = doc.noun_chunks
    assert_equal chunks.size, 2
    assert_equal chunks[0].text, "A phrase"
    assert_equal chunks[1].text, "another phrase"
  end

  def test_doc_sents
    doc = NLP_SM.read("This is a sentence. Here's another.")
    sents = doc.sents
    assert_equal sents.size, 2
    assert_equal sents.collect { |s| s.root.text }, %w[is 's]
  end

  def test_doc_ents
    doc = NLP_SM.read("Mr. Best flew to New York on Saturday morning.")
    ents = doc.ents
    assert_equal ents[0].label, "PERSON"
    assert_equal ents[0].text, "Best"
  end

  def test_doc_py_has_vector
    doc = NLP_SM.read("I like apples")
    assert doc.has_vector
  end

  def test_doc_py_vector
    skip "en_core_web_lg not installed" unless NLP_LG

    doc = NLP_LG.read("I like apples")
    assert_equal doc.vector.dtype, "float32"
    assert_equal doc.vector.shape.to_s, "(300,)"
  end

  def test_openai_query1
    skip "OPENAI_API_KEY not set" unless ENV["OPENAI_API_KEY"]

    doc = NLP_SM.read("The Beatles were an English rock band formed in Liverpool in 1960.")
    res = doc.openai_query(prompt: "Extract the topic of the document and list 10 entities (names, concepts, locations, etc.) that are relevant to the topic.", max_tokens: 1000)
    assert_instance_of String, res
  end

  def test_openai_query2
    skip "OPENAI_API_KEY not set" unless ENV["OPENAI_API_KEY"]

    doc = NLP_SM.read("The Beatles released 12 studio albums")
    res = doc.openai_query(prompt: "List token data of each of the words used in the sentence. Add 'meaning' property and value (brief semantic definition) to each token data. Output as a JSON object.", max_tokens: 1000)
    assert_instance_of String, res
  end

  def test_openai_completion
    skip "OPENAI_API_KEY not set" unless ENV["OPENAI_API_KEY"]

    doc = NLP_SM.read("Vladimir Nabokov was a")
    res = doc.openai_completion
    assert_instance_of String, res
  end

  def test_openai_embeddings
    skip "OPENAI_API_KEY not set" unless ENV["OPENAI_API_KEY"]

    doc = NLP_SM.read("Vladimir Nabokov was a Russian-American novelist, poet, translator and entomologist.")
    res = doc.openai_embeddings
    assert_instance_of Array, res
  end

  def test_openai_query_with_max_completion_tokens
    skip "OPENAI_API_KEY not set" unless ENV["OPENAI_API_KEY"]

    doc = NLP_SM.read("Hello world")
    res = doc.openai_query(prompt: "Translate to Japanese", max_completion_tokens: 100)
    assert_instance_of String, res
  end

  def test_openai_completion_with_max_completion_tokens
    skip "OPENAI_API_KEY not set" unless ENV["OPENAI_API_KEY"]

    doc = NLP_SM.read("Ruby is a")
    res = doc.openai_completion(max_completion_tokens: 100)
    assert_instance_of String, res
  end

  def test_openai_embeddings_dimensions
    skip "OPENAI_API_KEY not set" unless ENV["OPENAI_API_KEY"]

    doc = NLP_SM.read("Test sentence.")
    res = doc.openai_embeddings
    assert_instance_of Array, res
    assert_equal 1536, res.length # text-embedding-3-small default dimensions
  end

  # ============================
  # Language related methods
  # ============================

  def test_language_does_not_create_python_globals
    3.times { Spacy::Language.new("en_core_web_sm") }
    GC.start
    keys = PyCall.eval('[k for k in list(__import__("__main__").__dict__.keys()) if k.startswith("nlp_")]')
    assert_equal [], PyCall::List.call(keys).to_a
  end

  def test_language_spacy_nlp_id_compatibility
    id = nil
    _out, err = capture_io do
      id = NLP_SM.spacy_nlp_id
    end
    assert_match(/DEPRECATION/, err)
    refute_nil PyCall.eval("#{id}.vocab")
  ensure
    Spacy::Builtins.delattr(Spacy::PyMain, id) if id
  end

  def test_language_disable_pipes
    nlp = Spacy::Language.new
    nlp.select_pipes(disable: %w[tagger parser])
    nlp.initialize
    assert_empty %w[tagger parser] - nlp.disabled
    assert_empty %w[senter] - NLP_SM.disabled
  end

  def test_language_get_lexeme
    nlp = Spacy::Language.new
    king = nlp.get_lexeme("king")
    assert_equal king.text, "king"
  end

  def test_language_py_nlp_wraps_pipeline
    nlp = Spacy::Language.new(py_nlp: Spacy::PySpacy.load("en_core_web_sm"))
    doc = nlp.read("Hello world.")
    assert_equal %w[Hello world .], doc.tokens.map(&:text)
    assert_instance_of Spacy::Matcher, nlp.matcher
    assert_equal ["Hello world."], nlp.pipe(["Hello world."]).map(&:text)
    assert_equal "king", nlp.vocab("king").text
    assert nlp.read("The dog barked.").syntax_tree.start_with?("[S ") if RST_AVAILABLE
  end

  def test_language_py_nlp_and_model_are_exclusive
    assert_raises(ArgumentError) do
      Spacy::Language.new("en_core_web_sm", py_nlp: Spacy::PySpacy.load("en_core_web_sm"))
    end
  end

  def test_language_py_nlp_must_be_spacy_language
    assert_raises(ArgumentError) { Spacy::Language.new(py_nlp: "not a pipeline") }
  end

  def test_language_nil_model_is_rejected
    # An explicit nil (e.g. an unset ENV var passed straight through) must
    # fail validation, not silently load the default model
    err = assert_raises(ArgumentError) { Spacy::Language.new(nil) }
    assert_match(/Invalid model name/, err.message)
  end

  def test_language_most_similar
    skip "en_core_web_lg not installed" unless NLP_LG

    tokyo = NLP_LG.get_lexeme("Tokyo")
    japan = NLP_LG.get_lexeme("Japan")
    france = NLP_LG.get_lexeme("France")
    query = tokyo.vector - japan.vector + france.vector
    result = NLP_LG.most_similar(query, 10)
    assert result.collect { |r| r[:text] }.index("Paris") ||
      result.collect { |r| r[:text] }.index("PARIS")
  end

  def test_language_pipe
    skip "en_core_web_lg not installed" unless NLP_LG

    texts = ["Imagine there's no heaven", "It's easy if you try", "No hell below us", "Above us, only sky."]
    docs = NLP_LG.pipe(texts, disable: [], batch_size: 50)
    assert docs.first.class.name, "Spacy::Doc"
  end

  # ============================
  # Span related methods
  # ============================
  # Tests with a name having a "test_py" prefix uses spaCy methods
  # directly without a ruby wrapper method (hence not defined in ruby-spacy.rb)

  def test_span_each
    doc = NLP_SM.read("Hello everybody!")
    span = doc[0..]
    assert_equal span.class.name, "Spacy::Span"
    span.each do |token|
      assert_equal token.class.name, "Spacy::Token"
    end
  end

  def test_span_slice
    doc = NLP_SM.read("Give it back! He pleaded.")
    span1 = doc[0..3]
    span2 = doc.span(0..3)
    span3 = doc[0...4]
    span4 = doc.span(0, 4)
    assert_equal span1.text, span2.text
    assert_equal span2.text, span3.text
    assert_equal span3.text, span4.text
  end

  def test_span_size
    doc = NLP_SM.read("Give it back! He pleaded.")
    span = doc[0..3]
    assert_equal span.size, 4
  end

  def test_span_similarity
    skip "en_core_web_lg not installed" unless NLP_LG

    nlp = NLP_LG
    doc = nlp.read("green apples and red oranges")
    green_apples = doc.span(0, 2)
    red_oranges = doc.span(3, 2)
    apples_oranges = green_apples.similarity(red_oranges)
    oranges_apples = red_oranges.similarity(green_apples)
    assert_equal apples_oranges, oranges_apples
  end

  def test_span_ents
    doc = NLP_SM.read("Mr. Best flew to New York on Saturday morning.")
    ents = doc.span(0, 3).ents
    assert_equal ents[0].label_, "PERSON"
    assert_equal ents[0].text, "Best"
  end

  def test_span_sent
    doc = NLP_SM.read("Give it back! He pleaded.")
    assert_equal doc.span(0, 1).sent.text, "Give it back!"
  end

  def test_span_noun_chunks
    doc = NLP_SM.read("A phrase with another phrase occurs.")
    chunks = doc.span(2, 4).noun_chunks
    assert_equal chunks.size, 1
    assert_equal chunks[0].text, "another phrase"
  end

  def test_span_as_doc
    doc = NLP_SM.read("I like New York in Autumn.")
    span = doc[2..5]
    doc2 = span.as_doc
    assert_equal doc2.class.name, "Spacy::Doc"
  end

  def test_span_py_root
    doc = NLP_SM.read("I like New York in Autumn.")
    root = doc.span(2, 5).root
    assert_equal root.text, "York"
  end

  def test_span_conjuncts
    doc = NLP_SM.read("I like apples and oranges")
    assert_equal doc.span(2, 1).conjuncts[0].text, "oranges"
  end

  def test_span_lefts
    doc = NLP_SM.read("I like New York in Autumn.")
    assert_equal doc.span(3, 1).lefts[0].text, "New"
    assert_equal doc.span(3, 1).n_lefts, 1
  end

  def test_span_rights
    doc = NLP_SM.read("I like New York in Autumn.")
    assert_equal doc.span(3, 1).rights[0].text, "in"
    assert_equal doc.span(3, 1).n_rights, 1
  end

  def test_span_subtree
    doc = NLP_SM.read("Give it back! He pleaded.")
    assert_equal doc.span(0..3).subtree.size, 4
  end

  # ============================
  # Token related methods
  # ============================

  def test_token_subtree
    doc = NLP_SM.read("I like New York in Autumn.")
    token = doc[3] # "York"
    assert_equal token.class.name, "Spacy::Token"
    assert_equal token.subtree.map(&:text), %w[New York in Autumn]
  end

  def test_token_ancestors
    doc = NLP_SM.read("I like New York in Autumn.")
    token = doc[4] # "in"
    assert_equal token.class.name, "Spacy::Token"
    assert_equal token.ancestors.map(&:text), %w[York like]
  end

  def test_token_children
    doc = NLP_SM.read("I like New York in Autumn.")
    token = doc[1] # "like"
    assert_equal token.class.name, "Spacy::Token"
    assert_equal token.children.map(&:text), %w[I York .]
  end

  def test_token_lefts
    doc = NLP_SM.read("I like New York in Autumn.")
    token = doc[1] # "like"
    assert_equal token.class.name, "Spacy::Token"
    assert_equal token.lefts.map(&:text), ["I"]
  end

  def test_token_rights
    doc = NLP_SM.read("I like New York in Autumn.")
    token1 = doc[1] # "like"
    assert_equal token1.class.name, "Spacy::Token"
    assert_equal token1.rights.map(&:text), ["York", "."]
    token2 = doc[-1]
    assert_equal token2.to_s, "."
  end

  def test_token_morph
    doc = NLP_SM.read("I like New York in Autumn.")
    token1 = doc[1]  # like
    token2 = doc[-2] # Autumn
    assert_equal token1.morphology["Tense"], "Pres"
    assert_equal token1.morphology["VerbForm"], "Fin"
    assert_equal token2.morphology(hash: false), "Number=Sing"
  end

  def test_token_method_missing
    doc = NLP_SM.read("I like New York in Autumn.")
    tokens = doc.tokens
    selected = tokens.reject(&:is_stop)
    assert_equal selected.map(&:text), ["like", "New", "York", "Autumn", "."]
  end

  def test_token_orth_roundtrip
    # orth is an unsigned 64-bit hash; values >= 2**62 used to come back
    # corrupted (negative) or nil. Verify the value round-trips to the
    # original string via vocab_string_lookup. At least one token here is
    # expected to have a large hash (hash values are intentionally not
    # hardcoded; they depend on spaCy's hash function)
    doc = NLP_SM.read("apple orange banana")
    doc.tokens.each do |token|
      assert_equal token.text, NLP_SM.vocab_string_lookup(token.orth)
    end
    assert doc.tokens.any? { |t| t.orth >= 2**62 }, "expected at least one token with a hash >= 2**62"
  end

  def test_token_rank_of_oov_is_not_nil
    # The rank of an out-of-vocabulary token is the maximum uint64 value,
    # which used to cross the PyCall boundary as nil
    rank = NLP_SM.read("zxqwv").tokens.first.rank
    assert_kind_of Integer, rank
    assert rank.positive?
  end

  def test_token_method_missing_passthrough_types
    # Values that cannot be corrupted (booleans, small integers, Python
    # objects, methods with arguments) must be returned as-is
    token = NLP_SM.read("Hello world").tokens.first
    assert_equal true, token.is_alpha
    assert_equal 0, token.i
    refute_nil token.nbor(1)
  end

  # ============================
  # Matcher related methods
  # ============================

  def test_matcher_match
    matcher = NLP_SM.matcher
    matcher.add("US_PRESIDENT", [[{ lower: "barack" }, { lower: "obama" }]])

    doc = NLP_SM.read("Barack Obama was the 44th president of the United States")

    match = matcher.match(doc).first

    span = Spacy::Span.new(doc, start_index: match[:start_index], end_index: match[:end_index], options: { label: match[:match_id] })
    assert_equal span.text, "Barack Obama"
    assert_equal span.label_, "US_PRESIDENT"
  end

  def test_matcher_match_id_roundtrip
    matcher = NLP_SM.matcher
    # Use several labels so that at least some of their string-store hashes
    # exceed 2**62 (the exact hash values depend on spaCy's hash function,
    # so they are intentionally not hardcoded here)
    matcher.add("GREETING", [[{ LOWER: "hello" }, { IS_PUNCT: true }, { LOWER: "world" }]])
    matcher.add("COMPANY", [[{ LOWER: "acme" }]])
    matcher.add("COLOR", [[{ LOWER: "red" }]])

    doc = NLP_SM.read("Hello, world! I joined Acme and painted it red.")
    matches = matcher.match(doc)

    labels = matches.map { |m| m[:label] }
    assert_includes labels, "GREETING"
    assert_includes labels, "COMPANY"
    assert_includes labels, "COLOR"

    # match_id must survive the round trip back to the original label string
    # regardless of how large the underlying hash value is
    matches.each do |m|
      assert_equal m[:label], NLP_SM.vocab_string_lookup(m[:match_id])
    end
  end

  # ============================
  # Syntax trees (require rsyntaxtree >= Spacy::SyntaxTree::MIN_RSYNTAXTREE)
  # ============================
  # The notation itself is not compared literally (spaCy model updates can
  # change the parse); structure and SVG readback are verified instead.

  def syntax_tree_svg_texts(svg)
    svg.scan(%r{<text[^>]*>(.*?)</text>}m).flatten
       .map { |s| CGI.unescapeHTML(s.gsub(%r{<[^>]+>}, "")).gsub("￭", " ").strip }
  end

  # The given leaf words in SVG x order (left to right), or y order (top to
  # bottom) with axis: "y"
  def syntax_tree_svg_leaves_by_x(svg, words, axis: "x")
    svg.scan(%r{<text[^>]*?\b#{axis}='([\d.]+)'[^>]*>(.*?)</text>}m)
       .map { |x, t| [x.to_f, CGI.unescapeHTML(t.gsub(%r{<[^>]+>}, "")).gsub("￭", " ").strip] }
       .select { |_, t| words.include?(t) }
       .sort_by(&:first)
       .map(&:last)
  end

  # The lazily-loaded, memoized nlp for a MULTILINGUAL_MODELS language, or
  # nil when the model is not installed
  def multilingual_nlp(lang)
    @multilingual_nlps ||= {}
    return @multilingual_nlps[lang] if @multilingual_nlps.key?(lang)

    model = MULTILINGUAL_MODELS.fetch(lang)
    @multilingual_nlps[lang] = Spacy::Language.new(model) if Spacy::PySpacy.util.is_package(model)
    @multilingual_nlps[lang]
  end

  # An Arabic [nlp, doc] pair built by hand (no third-party pipeline needed):
  # spaCy lets you construct a Doc with explicit dependency annotations. The
  # UD-style lowercase "root" dep (the Stanza/UDPipe convention) doubles as
  # the regression test for root detection by self-head instead of
  # dep == "ROOT". Scratch variables go to the ruby_spacy_helpers namespace
  # so __main__ stays clean
  def arabic_doc
    PyCall.exec(<<~PY, globals: Spacy::PyHelpers.__dict__)
      import spacy
      from spacy.tokens import Doc as PyDocClass
      _nlp_ar = spacy.blank("ar")
      _doc_ar = PyDocClass(_nlp_ar.vocab,
                           words=["الكلب", "الكبير", "يجري"],
                           heads=[2, 0, 2], deps=["nsubj", "amod", "root"],
                           pos=["NOUN", "ADJ", "VERB"])
    PY
    nlp = Spacy::Language.new(py_nlp: Spacy::Builtins.getattr(Spacy::PyHelpers, "_nlp_ar"))
    doc = Spacy::Doc.new(nlp.py_nlp, py_doc: Spacy::Builtins.getattr(Spacy::PyHelpers, "_doc_ar"))
    [nlp, doc]
  end

  def test_syntax_tree_projection_bracket
    skip "rsyntaxtree >= #{Spacy::SyntaxTree::MIN_RSYNTAXTREE} not available" unless RST_AVAILABLE

    doc = NLP_SM.read("The quick brown fox jumped over the lazy dog near the river.")
    bracket = doc.syntax_tree
    assert bracket.start_with?("[S ")
    assert_includes bracket, "[%NP "
    # a chunk narrower than its projection is wrapped in an inner NP (NP -> NP PP)
    assert_includes bracket, "[NP [%NP "
    # spaCy's English models make the preposition the head, so a PP appears
    assert_includes bracket, "[PP "
  end

  def test_syntax_tree_chunks_bracket
    skip "rsyntaxtree >= #{Spacy::SyntaxTree::MIN_RSYNTAXTREE} not available" unless RST_AVAILABLE

    bracket = NLP_SM.read("The quick brown fox jumped over the lazy dog.").syntax_tree(style: :chunks)
    assert bracket.start_with?("[S ")
    assert_includes bracket, "[%NP "
    refute_includes bracket, "^" # no triangle notation
  end

  def test_syntax_tree_morphology_and_entities
    skip "rsyntaxtree >= #{Spacy::SyntaxTree::MIN_RSYNTAXTREE} not available" unless RST_AVAILABLE

    assert_includes NLP_SM.read("Hello world.").syntax_tree(morphology: true), "#("
    assert_includes NLP_SM.read("Barack Obama was the 44th president.").syntax_tree, "%@orange:"
  end

  def test_syntax_tree_svg_readback
    skip "rsyntaxtree >= #{Spacy::SyntaxTree::MIN_RSYNTAXTREE} not available" unless RST_AVAILABLE

    doc = NLP_SM.read("The quick brown fox jumped over the lazy dog near the river.")
    texts = syntax_tree_svg_texts(doc.syntax_tree(format: :svg))
    doc.tokens.reject { |t| t.pos == "PUNCT" }.each do |token|
      assert_includes texts, token.text
    end
  end

  def test_syntax_tree_special_characters
    skip "rsyntaxtree >= #{Spacy::SyntaxTree::MIN_RSYNTAXTREE} not available" unless RST_AVAILABLE

    doc = NLP_SM.read(%q{Tom's "well-known" C++11 code computed 2+2 at 5% [see #42] & more.})
    texts = syntax_tree_svg_texts(doc.syntax_tree(format: :svg))
    doc.tokens.reject { |t| t.pos == "PUNCT" }.each do |token|
      assert_includes texts, token.text
    end
  end

  def test_syntax_tree_span_second_sentence
    skip "rsyntaxtree >= #{Spacy::SyntaxTree::MIN_RSYNTAXTREE} not available" unless RST_AVAILABLE

    bracket = NLP_SM.read("I like apples. You like oranges.").sents[1].syntax_tree
    assert_includes bracket, "oranges"
    refute_includes bracket, "apples"
  end

  def test_syntax_tree_span_must_be_complete_subtree
    skip "rsyntaxtree >= #{Spacy::SyntaxTree::MIN_RSYNTAXTREE} not available" unless RST_AVAILABLE

    doc = NLP_SM.read("The quick brown fox jumped over the lazy dog.")
    # "fox jumped over": the head of the span is "jumped", whose subtree
    # extends outside the span, so drawing it would silently include
    # tokens outside the span
    err = assert_raises(ArgumentError) { doc.span(3..5).syntax_tree }
    assert_match(/complete subtree/, err.message)
  end

  def test_syntax_tree_projection_single_token_entity
    skip "rsyntaxtree >= #{Spacy::SyntaxTree::MIN_RSYNTAXTREE} not available" unless RST_AVAILABLE

    # a single-token chunk / named entity must keep its background and label
    bracket = NLP_SM.read("Apple is in California.").syntax_tree
    assert_includes bracket, "%@orange:"
  end

  def test_syntax_tree_multi_sentence_doc_raises
    skip "rsyntaxtree >= #{Spacy::SyntaxTree::MIN_RSYNTAXTREE} not available" unless RST_AVAILABLE

    err = assert_raises(ArgumentError) { NLP_SM.read("I like apples. You like oranges.").syntax_tree }
    assert_match(/sents\.map/, err.message)
  end

  def test_syntax_tree_without_parser_raises
    skip "rsyntaxtree >= #{Spacy::SyntaxTree::MIN_RSYNTAXTREE} not available" unless RST_AVAILABLE

    doc = Spacy::Doc.new(Spacy::PySpacy.blank("en"), text: "Hello world")
    err = assert_raises(ArgumentError) { doc.syntax_tree }
    assert_match(/dependency parse/, err.message)
  end

  def test_syntax_tree_option_validation
    skip "rsyntaxtree >= #{Spacy::SyntaxTree::MIN_RSYNTAXTREE} not available" unless RST_AVAILABLE

    doc = NLP_SM.read("Hello world.")
    assert_raises(ArgumentError) { doc.syntax_tree(font_size: 12) } # unknown option
    assert_raises(ArgumentError) { doc.syntax_tree(format: :svg, hyphen: "markup") } # hyphen is fixed
    assert_raises(ArgumentError) { doc.syntax_tree(fontsize: 12) } # drawing options with :bracket
  end

  def test_syntax_tree_accepts_options_without_a_default
    skip "rsyntaxtree >= #{Spacy::SyntaxTree::MIN_RSYNTAXTREE} not available" unless RST_AVAILABLE
    skip "rsyntaxtree does not list its options (OPTION_KEYS)" unless defined?(::OPTION_KEYS)

    svg = NLP_SM.read("Hello world.").syntax_tree(format: :svg, corner_label: "*", corner_label_color: "red")
    assert_includes syntax_tree_svg_texts(svg), "*"
  end

  def test_syntax_tree_png_is_binary
    skip "rsyntaxtree >= #{Spacy::SyntaxTree::MIN_RSYNTAXTREE} not available" unless RST_AVAILABLE

    png = NLP_SM.read("Hello world.").syntax_tree(format: :png)
    assert_equal Encoding::BINARY, png.encoding
  end

  # --- Multilingual: each language exercises a different path -------------

  def test_syntax_tree_japanese_entities_and_svg
    skip "rsyntaxtree >= #{Spacy::SyntaxTree::MIN_RSYNTAXTREE} not available" unless RST_AVAILABLE
    nlp = multilingual_nlp("ja") or skip "ja_core_news_sm not installed"

    doc = nlp.read("太郎は花子が書いた手紙を京都で読んだ。")
    # a named-entity chunk gets a two-line label: background color + label
    # (the \n is rsyntaxtree's label line break, a literal backslash-n here)
    assert_includes doc.syntax_tree, '%@orange:NP\nPERSON'
    # tokens without spaces must survive the round trip to SVG and back
    texts = syntax_tree_svg_texts(doc.syntax_tree(format: :svg))
    doc.tokens.reject { |t| t.pos == "PUNCT" }.each do |token|
      assert_includes texts, token.text
    end
  end

  def test_syntax_tree_russian_without_noun_chunks
    skip "rsyntaxtree >= #{Spacy::SyntaxTree::MIN_RSYNTAXTREE} not available" unless RST_AVAILABLE
    nlp = multilingual_nlp("ru") or skip "ru_core_news_sm not installed"

    doc = nlp.read("Старый профессор читал в библиотеке интересную книгу.")
    # ru_core_news_sm has no noun chunk iterator (spaCy E894)
    err = assert_raises(ArgumentError) { doc.syntax_tree(style: :chunks) }
    assert_match(/noun chunks are not available/, err.message)
    # projection works, without chunk backgrounds
    bracket = doc.syntax_tree
    assert bracket.start_with?("[S ")
    refute_includes bracket, "%"
    # Cyrillic leaves survive the round trip to SVG and back
    texts = syntax_tree_svg_texts(doc.syntax_tree(format: :svg))
    doc.tokens.reject { |t| t.pos == "PUNCT" }.each do |token|
      assert_includes texts, token.text
    end
  end

  def test_syntax_tree_german_chunk_backgrounds
    skip "rsyntaxtree >= #{Spacy::SyntaxTree::MIN_RSYNTAXTREE} not available" unless RST_AVAILABLE
    nlp = multilingual_nlp("de") or skip "de_core_news_sm not installed"

    bracket = nlp.read("Der alte Professor las gestern ein interessantes Buch.").syntax_tree
    # chunk backgrounds are not English-specific
    assert_includes bracket, "[%NP "
  end

  def test_syntax_tree_chinese_entities_without_chunks
    skip "rsyntaxtree >= #{Spacy::SyntaxTree::MIN_RSYNTAXTREE} not available" unless RST_AVAILABLE
    nlp = multilingual_nlp("zh") or skip "zh_core_web_sm not installed"

    doc = nlp.read("老教授昨天在图书馆读了一本有趣的书。")
    assert_raises(ArgumentError) { doc.syntax_tree(style: :chunks) }
    # the model tags named entities, but with no noun chunks there is nothing
    # for a background to attach to
    refute_empty doc.ents
    refute_includes doc.syntax_tree, "%"
  end

  # --- Right-to-left languages --------------------------------------------

  def test_syntax_tree_lowercase_root_dep
    skip "rsyntaxtree >= #{Spacy::SyntaxTree::MIN_RSYNTAXTREE} not available" unless RST_AVAILABLE

    _nlp, doc = arabic_doc
    # UD-style pipelines (Stanza/UDPipe) use a lowercase "root" dep; the
    # hand-built doc carries one. The notation follows word order regardless
    assert_equal "[S [NP [NOUN الكلب] [ADJ الكبير]] [VERB يجري]]", doc.syntax_tree
  end

  def test_syntax_tree_rtl_mirrored_by_default
    skip "rsyntaxtree >= #{Spacy::SyntaxTree::MIN_RSYNTAXTREE} not available" unless RST_AVAILABLE

    words = %w[الكلب الكبير يجري]
    _nlp, doc = arabic_doc
    # RTL languages are drawn mirrored (leaves run right to left)...
    assert_equal words.reverse, syntax_tree_svg_leaves_by_x(doc.syntax_tree(format: :svg), words)
    # ...unless the caller overrides it
    assert_equal words, syntax_tree_svg_leaves_by_x(doc.syntax_tree(format: :svg, mirror: "off"), words)
  end

  def test_syntax_tree_rtl_left_to_right_layout_not_mirrored
    skip "rsyntaxtree >= #{Spacy::SyntaxTree::MIN_RSYNTAXTREE} not available" unless RST_AVAILABLE

    words = %w[الكلب الكبير يجري]
    _nlp, doc = arabic_doc
    # Laid out left to right, the leaves run down the page in word order
    [{ direction: "ltr" }, { "direction" => "ltr" }, { direction: :ltr }].each do |opts|
      svg = doc.syntax_tree(format: :svg, **opts)
      assert_equal words, syntax_tree_svg_leaves_by_x(svg, words, axis: "y")
    end
  end

  def test_syntax_tree_symbol_option_values
    skip "rsyntaxtree >= #{Spacy::SyntaxTree::MIN_RSYNTAXTREE} not available" unless RST_AVAILABLE

    doc = NLP_SM.read("Hello world.")
    assert_equal doc.syntax_tree(format: :svg, direction: "ltr"), doc.syntax_tree(format: :svg, direction: :ltr)
  end

  # The leaf words drawn on each row of an SVG tree, as {y => [word, ...]}
  def syntax_tree_svg_rows(svg, words)
    svg.scan(%r{<text[^>]*?\by='([\d.]+)'[^>]*>(.*?)</text>}m)
       .map { |y, t| [y.to_f, CGI.unescapeHTML(t.gsub(%r{<[^>]+>}, "")).gsub("￭", " ").strip] }
       .select { |_, t| words.include?(t) }
       .group_by(&:first).transform_values { |pairs| pairs.map(&:last) }
  end

  def test_syntax_tree_leaves_share_one_row
    skip "rsyntaxtree >= #{Spacy::SyntaxTree::MIN_RSYNTAXTREE} not available" unless RST_AVAILABLE

    # The words sit at different depths of the projection tree
    doc = NLP_SM.read("The fox saw the river.")
    words = %w[The fox saw the river]
    rows = syntax_tree_svg_rows(doc.syntax_tree(format: :svg), words)
    assert_equal 1, rows.size
    assert_equal words.sort, rows.values.first.sort
    assert_operator syntax_tree_svg_rows(doc.syntax_tree(format: :svg, leaf_align: "off"), words).size, :>, 1
  end

  # The nodes joined by the highlighted edges of a JSON tree, as
  # [edge count, node ids, {node id => degree}]
  def syntax_tree_json_path(json)
    edges = JSON.parse(json)["edges"].select { |e| e["on_path"] }
    degree = Hash.new(0)
    edges.each { |e| degree[e["from"]] += 1; degree[e["to"]] += 1 }
    [edges.size, degree.keys, degree]
  end

  def test_syntax_tree_path_highlights_route_between_tokens
    skip "rsyntaxtree >= #{Spacy::SyntaxTree::MIN_RSYNTAXTREE} not available" unless RST_AVAILABLE

    doc = NLP_SM.read("The fox saw the river.")
    fox, river = doc[1], doc[4]
    [{}, { morphology: true }, { style: :chunks }].each do |opts|
      assert_equal 2, doc.syntax_tree(path: [fox, river], **opts).scan("+=1").size
      tree = JSON.parse(doc.syntax_tree(format: :json, path: [fox, river], **opts))
      nodes = tree["nodes"].to_h { |n| [n["id"], n] }
      count, ids, degree = syntax_tree_json_path(tree.to_json)
      # One unbroken route: n nodes joined by n - 1 edges, with two ends
      assert_equal ids.size - 1, count
      ends = ids.select { |id| degree[id] == 1 }
      assert_equal 2, ends.size
      # It climbs to the root, since the subject and the object meet only there
      assert(ids.any? { |id| nodes[id]["parent"].nil? })
      # Each end is the tag above one of the two words
      end_words = ends.map do |id|
        nodes[id]["children"].map { |c| nodes[c]["label"]["raw"] }
      end
      assert_equal [["fox"], ["river"]], end_words.sort, opts.inspect
    end
    assert_equal 0, syntax_tree_json_path(doc.syntax_tree(format: :json)).first
  end

  def test_syntax_tree_path_validation
    skip "rsyntaxtree >= #{Spacy::SyntaxTree::MIN_RSYNTAXTREE} not available" unless RST_AVAILABLE

    doc = NLP_SM.read("The fox saw the river.")
    other = NLP_SM.read("The fox ran.")
    [[doc[1]], [doc[1], doc[1]], [1, 4], [doc[1], other[1]], [doc[1], doc[5]]].each do |path|
      assert_raises(ArgumentError, path.inspect) { doc.syntax_tree(path: path) }
    end
    # Punctuation is drawn, and so can end a path, when it is kept
    assert_equal 2, doc.syntax_tree(path: [doc[1], doc[5]], punctuation: true).scan("+=1").size
    # A span accepts only its own tokens
    chunk = doc.noun_chunks.last
    assert_raises(ArgumentError) { chunk.syntax_tree(path: [doc[1], doc[4]]) }
    assert_equal 2, chunk.syntax_tree(path: [doc[3], doc[4]]).scan("+=1").size
  end

  def test_syntax_tree_ltr_not_mirrored
    skip "rsyntaxtree >= #{Spacy::SyntaxTree::MIN_RSYNTAXTREE} not available" unless RST_AVAILABLE

    words = %w[Hello world]
    svg = NLP_SM.read("Hello world.").syntax_tree(format: :svg)
    assert_equal words, syntax_tree_svg_leaves_by_x(svg, words)
  end

  # ============================
  # Lexeme related methods
  # ============================

  def test_lexeme
    doc = NLP_SM.read("I like New York in Autumn.")
    token = doc.tokens[-2] # Autumn
    lexeme_1 = token.lexeme
    lexeme_2 = NLP_SM.vocab "Summer"
    assert lexeme_1.instance_of?(Spacy::Lexeme)
    assert lexeme_2.instance_of?(Spacy::Lexeme)
  end

  def test_lexeme_similarity
    skip "en_core_web_lg not installed" unless NLP_LG

    lexeme_lemon = NLP_LG.vocab "lemon"
    lexeme_orange = NLP_LG.vocab "orange"
    lexeme_book = NLP_LG.vocab "book"
    assert lexeme_lemon.similarity(lexeme_orange) > lexeme_lemon.similarity(lexeme_book)
  end

  # ============================
  # Timeout and Retrial
  # ============================

  def test_language_initialization_with_timeout
    err = assert_raises(RuntimeError) do
      Spacy::Language.new("en_core_web_sm", timeout: 0.05, max_retrial: 0)
    end
    assert_match(/PyCall execution timed out after 0\.05 seconds/, err.message)
  end

  def test_language_initialization_with_retries
    Spacy::PyHelpers.stub :load_with_timeout, ->(*_args) { raise StandardError.new("Simulated failure") } do
      err = assert_raises(RuntimeError) do
        Spacy::Language.new("en_core_web_sm", max_retrial: 3)
      end
      assert_match(/Failed to initialize Spacy after 3 attempts: Simulated failure/, err.message)
    end
  end

  # ============================
  # Serialization
  # ============================

  def test_doc_to_bytes
    doc = NLP_SM.read("Apple Inc. was founded by Steve Jobs.")
    bytes = doc.to_bytes
    assert_instance_of String, bytes
    assert bytes.encoding == Encoding::BINARY
    assert bytes.length > 0
  end

  def test_doc_from_bytes
    original_doc = NLP_SM.read("Apple Inc. was founded by Steve Jobs.")
    bytes = original_doc.to_bytes

    restored_doc = Spacy::Doc.from_bytes(NLP_SM, bytes)
    assert_instance_of Spacy::Doc, restored_doc
    assert_equal original_doc.text, restored_doc.text
    assert_equal original_doc.tokens.map(&:text), restored_doc.tokens.map(&:text)
  end

  def test_doc_serialization_preserves_entities
    doc = NLP_SM.read("Apple Inc. was founded by Steve Jobs in California.")
    bytes = doc.to_bytes

    restored_doc = Spacy::Doc.from_bytes(NLP_SM, bytes)
    original_ents = doc.ents.map { |e| [e.text, e.label] }
    restored_ents = restored_doc.ents.map { |e| [e.text, e.label] }
    assert_equal original_ents, restored_ents
  end

  # ============================
  # PhraseMatcher
  # ============================

  def test_phrase_matcher_basic
    matcher = NLP_SM.phrase_matcher
    matcher.add("PRODUCT", ["iPhone", "MacBook Pro"])

    doc = NLP_SM.read("I bought an iPhone and a MacBook Pro yesterday.")
    matches = matcher.match(doc)

    assert_equal 2, matches.length
    assert matches.all? { |m| m.is_a?(Spacy::Span) }
    texts = matches.map(&:text)
    assert_includes texts, "iPhone"
    assert_includes texts, "MacBook Pro"
  end

  def test_phrase_matcher_case_insensitive
    matcher = NLP_SM.phrase_matcher(attr: "LOWER")
    matcher.add("COMPANY", ["apple", "google", "microsoft"])

    doc = NLP_SM.read("Apple and GOOGLE are tech companies. Microsoft is too.")
    matches = matcher.match(doc)

    assert_equal 3, matches.length
    texts = matches.map(&:text)
    assert_includes texts, "Apple"
    assert_includes texts, "GOOGLE"
    assert_includes texts, "Microsoft"
  end

  def test_phrase_matcher_with_labels
    matcher = NLP_SM.phrase_matcher
    matcher.add("FRUIT", ["apple", "orange"])
    matcher.add("COLOR", ["red", "blue"])

    doc = NLP_SM.read("I like red apple and blue orange.")
    matches = matcher.match(doc)

    labels = matches.map(&:label)
    assert_includes labels, "FRUIT"
    assert_includes labels, "COLOR"
  end

  def test_phrase_matcher_no_matches
    matcher = NLP_SM.phrase_matcher
    matcher.add("PRODUCT", ["iPhone", "MacBook"])

    doc = NLP_SM.read("I went to the store.")
    matches = matcher.match(doc)

    assert_empty matches
  end

  # ============================
  # New tests for improvements
  # ============================

  def test_doc_ents_returns_spans
    doc = NLP_SM.read("Mr. Best flew to New York on Saturday morning.")
    ents = doc.ents
    ents.each do |ent|
      assert_instance_of Spacy::Span, ent
      assert_instance_of String, ent.label
      assert_instance_of String, ent.text
    end
  end

  def test_token_idx
    doc = NLP_SM.read("Hello world!")
    tokens = doc.tokens
    assert_equal 0, tokens[0].idx
    assert_equal 6, tokens[1].idx
  end

  def test_language_invalid_model_name
    assert_raises(ArgumentError) do
      Spacy::Language.new("en'; import os; os.system('echo hacked') #")
    end
  end

  def test_doc_span_negative_index
    doc = NLP_SM.read("Give it back! He pleaded.")
    span = doc.span(-3..-1)
    assert_equal "He pleaded.", span.text
  end

  def test_doc_span_endless_range
    doc = NLP_SM.read("Give it back! He pleaded.")
    span = doc.span(4..)
    assert_equal "He pleaded.", span.text
  end

  def test_respond_to_missing
    doc = NLP_SM.read("Hello world")
    token = doc.tokens.first
    span = doc[0..1]
    lexeme = NLP_SM.vocab("hello")

    # Python attributes that exist
    assert doc.respond_to?(:has_vector)
    assert token.respond_to?(:is_stop)
    assert span.respond_to?(:start)

    # Ruby methods
    assert doc.respond_to?(:tokens)
    assert token.respond_to?(:lemma)
    assert span.respond_to?(:label)
    assert lexeme.respond_to?(:lower)
  end

  def test_openai_embeddings_with_dimensions
    skip "OPENAI_API_KEY not set" unless ENV["OPENAI_API_KEY"]

    doc = NLP_SM.read("Test sentence.")
    res = doc.openai_embeddings(dimensions: 256)
    assert_instance_of Array, res
    assert_equal 256, res.length
  end

  def test_openai_query_with_response_format
    skip "OPENAI_API_KEY not set" unless ENV["OPENAI_API_KEY"]

    doc = NLP_SM.read("List three colors.")
    res = doc.openai_query(
      prompt: "Return a JSON object with a key 'colors' containing an array of color names from the text.",
      response_format: { type: "json_object" }
    )
    assert_instance_of String, res
    parsed = JSON.parse(res)
    assert_instance_of Hash, parsed
  end

  def test_memory_zone
    major, minor = Spacy::SpacyVersion.split(".").map(&:to_i)
    if major > 3 || (major == 3 && minor >= 8)
      NLP_SM.memory_zone do
        doc = NLP_SM.read("Hello world")
        assert_instance_of Spacy::Doc, doc
      end
    else
      assert_raises(NotImplementedError) do
        NLP_SM.memory_zone { }
      end
    end
  end

  def test_inspect_does_not_include_py_objects
    doc = NLP_SM.read("Hello")
    # instance_variables_to_inspect is defined for Ruby 4.0+
    if doc.respond_to?(:instance_variables_to_inspect) && RUBY_VERSION >= "4.0"
      inspect_str = doc.inspect
      refute_match(/@py_doc/, inspect_str)
      refute_match(/@py_nlp/, inspect_str)
      assert_match(/@text/, inspect_str)
    else
      # On older Ruby versions, just verify the method is defined
      assert_equal [:@text], doc.instance_variables_to_inspect
    end
  end

  def test_span_to_s
    doc = NLP_SM.read("Hello world!")
    span = doc[0..1]
    assert_equal "Hello world", span.to_s
    assert_equal span.text, span.to_s
  end

  # ============================
  # Doc#linguistic_summary
  # ============================

  def test_linguistic_summary_default
    doc = NLP_SM.read("Apple Inc. was founded by Steve Jobs.")
    summary = doc.linguistic_summary
    parsed = JSON.parse(summary)

    assert_instance_of Hash, parsed
    assert_equal "Apple Inc. was founded by Steve Jobs.", parsed["text"]
    assert_instance_of Array, parsed["tokens"]
    assert parsed["tokens"].length > 0
    # Default token_attributes: :text, :lemma, :pos, :dep, :head
    first_token = parsed["tokens"].first
    assert first_token.key?("text")
    assert first_token.key?("lemma")
    assert first_token.key?("pos")
    assert first_token.key?("dep")
    assert first_token.key?("head")
    assert_instance_of Array, parsed["entities"]
    assert_instance_of Array, parsed["noun_chunks"]
    # :sentences not included by default
    refute parsed.key?("sentences")
  end

  def test_linguistic_summary_custom_sections
    doc = NLP_SM.read("This is a test. Here is another sentence.")
    summary = doc.linguistic_summary(sections: [:text, :sentences])
    parsed = JSON.parse(summary)

    assert parsed.key?("text")
    assert parsed.key?("sentences")
    assert_instance_of Array, parsed["sentences"]
    assert_equal 2, parsed["sentences"].length
    refute parsed.key?("tokens")
    refute parsed.key?("entities")
  end

  def test_linguistic_summary_custom_token_attributes
    doc = NLP_SM.read("Hello world")
    summary = doc.linguistic_summary(
      sections: [:tokens],
      token_attributes: [:text, :tag, :morphology]
    )
    parsed = JSON.parse(summary)

    first_token = parsed["tokens"].first
    assert first_token.key?("text")
    assert first_token.key?("tag")
    assert first_token.key?("morphology")
    assert_instance_of Hash, first_token["morphology"]
    refute first_token.key?("lemma")
    refute first_token.key?("pos")
  end

  def test_linguistic_summary_entities_contain_labels
    doc = NLP_SM.read("Mr. Best flew to New York on Saturday morning.")
    summary = doc.linguistic_summary(sections: [:entities])
    parsed = JSON.parse(summary)

    assert parsed["entities"].length > 0
    parsed["entities"].each do |ent|
      assert ent.key?("text")
      assert ent.key?("label")
      assert_instance_of String, ent["label"]
    end
  end

  # ============================
  # OpenAIHelper (API key not required)
  # ============================

  def test_with_openai_yields_helper
    ENV.stub :[], ->(key) { key == "OPENAI_API_KEY" ? "dummy-key" : nil } do
      NLP_SM.with_openai do |helper|
        assert_instance_of Spacy::OpenAIHelper, helper
        assert_equal Spacy::OpenAIClient::DEFAULT_MODEL, helper.model
      end
    end
  end

  def test_with_openai_returns_block_value
    ENV.stub :[], ->(key) { key == "OPENAI_API_KEY" ? "dummy-key" : nil } do
      result = NLP_SM.with_openai { |_ai| 42 }
      assert_equal 42, result
    end
  end

  def test_openai_helper_requires_api_key
    original = ENV["OPENAI_API_KEY"]
    begin
      ENV["OPENAI_API_KEY"] = nil
      err = assert_raises(RuntimeError) do
        Spacy::OpenAIHelper.new
      end
      assert_match(/OPENAI_API_KEY/, err.message)
    ensure
      ENV["OPENAI_API_KEY"] = original
    end
  end

  # ============================
  # OpenAI integration (API key required)
  # ============================

  def test_with_openai_chat_basic
    skip "OPENAI_API_KEY not set" unless ENV["OPENAI_API_KEY"]

    result = NLP_SM.with_openai do |ai|
      ai.chat(user: "Say 'hello' and nothing else.")
    end
    assert_instance_of String, result
    assert result.length > 0
  end

  def test_with_openai_chat_with_linguistic_summary
    skip "OPENAI_API_KEY not set" unless ENV["OPENAI_API_KEY"]

    doc = NLP_SM.read("Apple Inc. was founded by Steve Jobs in California.")
    result = NLP_SM.with_openai do |ai|
      ai.chat(
        system: "You are a linguistic analyst. Respond with a brief analysis.",
        user: doc.linguistic_summary
      )
    end
    assert_instance_of String, result
    assert result.length > 0
  end

  def test_with_openai_with_pipe
    skip "OPENAI_API_KEY not set" unless ENV["OPENAI_API_KEY"]

    texts = ["The bank approved the loan.", "I sat on the river bank."]
    results = NLP_SM.with_openai do |ai|
      NLP_SM.pipe(texts).map do |doc|
        ai.chat(
          system: "Identify the meaning of 'bank' in one word.",
          user: doc.linguistic_summary
        )
      end
    end
    assert_instance_of Array, results
    assert_equal 2, results.length
    results.each { |r| assert_instance_of String, r }
  end

  def test_with_openai_embeddings
    skip "OPENAI_API_KEY not set" unless ENV["OPENAI_API_KEY"]

    result = NLP_SM.with_openai do |ai|
      ai.embeddings("Hello world")
    end
    assert_instance_of Array, result
    assert result.length > 0
  end

  def test_with_openai_chat_schema
    skip "OPENAI_API_KEY not set" unless ENV["OPENAI_API_KEY"]

    schema = {
      type: "object",
      properties: { greeting: { type: "string" } },
      required: ["greeting"],
      additionalProperties: false
    }
    result = NLP_SM.with_openai do |ai|
      ai.chat(user: "Greet me in one word.", schema: schema)
    end
    assert_instance_of Hash, result
    assert_instance_of String, result["greeting"]
  end

  # ============================
  # LLM providers (API key not required)
  # ============================

  def test_with_llm_openai_yields_openai_helper
    ENV.stub :[], ->(key) { key == "OPENAI_API_KEY" ? "dummy-key" : nil } do
      NLP_SM.with_llm(provider: :openai) do |helper|
        assert_instance_of Spacy::OpenAIHelper, helper
      end
    end
  end

  def test_with_llm_anthropic_yields_anthropic_helper
    NLP_SM.with_llm(provider: :anthropic, access_token: "dummy-key") do |helper|
      assert_instance_of Spacy::AnthropicHelper, helper
      assert_equal Spacy::AnthropicClient::DEFAULT_MODEL, helper.model
    end
  end

  def test_with_llm_ollama_needs_no_api_key
    ENV.stub :[], ->(_key) { nil } do
      NLP_SM.with_llm(provider: :ollama, model: "llama3.2") do |helper|
        assert_instance_of Spacy::OpenAIHelper, helper
        assert_equal "llama3.2", helper.model
      end
    end
  end

  def test_with_llm_unknown_provider_raises
    assert_raises(ArgumentError) do
      NLP_SM.with_llm(provider: :nonexistent) { |_helper| }
    end
  end

  def test_anthropic_helper_requires_api_key
    original = ENV["ANTHROPIC_API_KEY"]
    begin
      ENV["ANTHROPIC_API_KEY"] = nil
      err = assert_raises(RuntimeError) do
        Spacy::AnthropicHelper.new
      end
      assert_match(/ANTHROPIC_API_KEY/, err.message)
    ensure
      ENV["ANTHROPIC_API_KEY"] = original
    end
  end

  def test_anthropic_embeddings_not_supported
    helper = Spacy::AnthropicHelper.new(access_token: "dummy-key")
    assert_raises(NotImplementedError) { helper.embeddings("Hello") }
  end

  # ============================
  # LLM clients against a local stub server (no network / API key)
  # ============================

  # Serves the given [status, body_hash, extra_headers] responses sequentially
  # over HTTP; extra_headers is optional. Yields the port and an array that
  # collects the parsed JSON body of each request.
  def with_stub_llm_server(responses)
    server = TCPServer.new("127.0.0.1", 0)
    port = server.addr[1]
    requests = []
    thread = Thread.new do
      responses.each do |status, body, headers|
        client = server.accept
        content_length = 0
        while (line = client.gets)
          break if line == "\r\n"

          content_length = line.split(":", 2)[1].to_i if line.downcase.start_with?("content-length")
        end
        requests << JSON.parse(client.read(content_length)) if content_length.positive?
        json = body.to_json
        extra = (headers || {}).map { |key, value| "#{key}: #{value}\r\n" }.join
        client.write("HTTP/1.1 #{status} X\r\nContent-Type: application/json\r\n#{extra}" \
                     "Content-Length: #{json.bytesize}\r\nConnection: close\r\n\r\n#{json}")
        client.close
      end
    end
    yield port, requests
  ensure
    thread&.join(2)
    server&.close
  end

  def test_openai_client_custom_base_url
    chat_response = { "choices" => [{ "message" => { "content" => "hello from stub" } }] }
    with_stub_llm_server([[200, chat_response]]) do |port|
      client = Spacy::OpenAIClient.new(access_token: "dummy",
                                       base_url: "http://127.0.0.1:#{port}/v1")
      response = client.chat(model: "stub-model", messages: [{ role: "user", content: "hi" }])
      assert_equal "hello from stub", response.dig("choices", 0, "message", "content")
    end
  end

  OPENAI_OK = { "choices" => [{ "message" => { "content" => "ok" }, "finish_reason" => "stop" }] }.freeze
  ANTHROPIC_OK = { "content" => [{ "type" => "text", "text" => "ok" }], "stop_reason" => "end_turn" }.freeze

  def test_openai_helper_sends_reasoning_effort
    with_stub_llm_server([[200, OPENAI_OK], [200, OPENAI_OK], [200, OPENAI_OK]]) do |port, requests|
      base_url = "http://127.0.0.1:#{port}/v1"
      Spacy::OpenAIHelper.new(access_token: "dummy", base_url: base_url).chat(user: "hi")
      helper = Spacy::OpenAIHelper.new(access_token: "dummy", base_url: base_url, reasoning_effort: "low")
      helper.chat(user: "hi")
      helper.chat(user: "hi", reasoning_effort: "high")
      refute requests[0].key?("reasoning_effort")
      assert_equal Spacy::LLMClientBase::DEFAULT_MAX_TOKENS, requests[0]["max_completion_tokens"]
      assert_equal %w[low high], requests[1..].map { |r| r["reasoning_effort"] }
    end
  end

  def test_anthropic_helper_sends_effort
    schema = { type: "object", properties: { a: { type: "string" } }, required: ["a"], additionalProperties: false }
    responses = [[200, ANTHROPIC_OK], [200, ANTHROPIC_OK],
                 [200, { "content" => [{ "type" => "text", "text" => '{"a":"x"}' }], "stop_reason" => "end_turn" }]]
    with_stub_llm_server(responses) do |port, requests|
      base_url = "http://127.0.0.1:#{port}/v1"
      Spacy::AnthropicHelper.new(access_token: "dummy", base_url: base_url).chat(user: "hi")
      helper = Spacy::AnthropicHelper.new(access_token: "dummy", base_url: base_url, effort: "low")
      helper.chat(user: "hi")
      assert_equal({ "a" => "x" }, helper.chat(user: "hi", effort: "high", schema: schema))
      refute requests[0].key?("output_config")
      assert_equal Spacy::LLMClientBase::DEFAULT_MAX_TOKENS, requests[0]["max_tokens"]
      assert_equal({ "effort" => "low" }, requests[1]["output_config"])
      assert_equal "high", requests[2].dig("output_config", "effort")
      assert_equal "json_schema", requests[2].dig("output_config", "format", "type")
    end
  end

  def test_openai_query_offers_tools_without_reasoning
    tool_call = { "choices" => [{ "message" => { "role" => "assistant", "content" => nil, "tool_calls" => [
      { "id" => "call_1", "type" => "function", "function" => { "name" => "get_tokens", "arguments" => "{}" } }
    ] }, "finish_reason" => "tool_calls" }] }
    doc = NLP_SM.read("Hello world")
    with_stub_llm_server([[200, tool_call], [200, OPENAI_OK], [200, OPENAI_OK]]) do |port, requests|
      client = Spacy::OpenAIClient.new(access_token: "dummy", base_url: "http://127.0.0.1:#{port}/v1")
      Spacy::OpenAIClient.stub :new, client do
        assert_equal "ok", doc.openai_query(access_token: "dummy", prompt: "Analyze.")
        doc.openai_query(access_token: "dummy", prompt: "Analyze.", reasoning_effort: nil)
      end
      assert_equal 3, requests.size
      assert_equal "get_tokens", requests[0].dig("tools", 0, "function", "name")
      assert_equal %w[none none], requests[0..1].map { |r| r["reasoning_effort"] }
      refute requests[2].key?("reasoning_effort")
    end
  end

  # Runs openai_query against the stub server with the given responses and
  # returns the parsed request bodies
  def openai_query_requests(doc, responses)
    result = nil
    requests = nil
    with_stub_llm_server(responses) do |port, reqs|
      client = Spacy::OpenAIClient.new(access_token: "dummy", base_url: "http://127.0.0.1:#{port}/v1")
      Spacy::OpenAIClient.stub :new, client do
        result = doc.openai_query(access_token: "dummy", prompt: "Analyze.")
      end
      requests = reqs
    end
    [result, requests]
  end

  def tool_calls_response(*calls)
    tool_calls = calls.each_with_index.map do |(name, arguments), i|
      { "id" => "call_#{i}", "type" => "function", "function" => { "name" => name, "arguments" => arguments } }
    end
    { "choices" => [{ "message" => { "role" => "assistant", "content" => nil, "tool_calls" => tool_calls },
                      "finish_reason" => "tool_calls" }] }
  end

  def test_openai_query_get_tokens_analyzes_requested_text
    doc = NLP_SM.read("Hello world")
    responses = [[200, tool_calls_response(["get_tokens", { text: "Dogs bark" }.to_json], ["get_tokens", "{}"])],
                 [200, OPENAI_OK]]
    result, requests = openai_query_requests(doc, responses)
    assert_equal "ok", result
    answers = requests[1]["messages"].select { |m| m["role"] == "tool" }
    assert_equal %w[call_0 call_1], answers.map { |m| m["tool_call_id"] }
    assert_equal [%w[Dogs bark], %w[Hello world]],
                 answers.map { |m| JSON.parse(m["content"]).map { |t| t["surface"] } }
  end

  def test_openai_query_answers_unknown_tools_and_bad_arguments
    doc = NLP_SM.read("Hello world")
    responses = [[200, tool_calls_response(["get_weather", "{}"], ["get_tokens", "not json"],
                                           ["get_tokens", '{"text": 1}'], ["get_tokens", { text: "x" }])],
                 [200, OPENAI_OK]]
    result, requests = openai_query_requests(doc, responses)
    assert_equal "ok", result
    answers = requests[1]["messages"].select { |m| m["role"] == "tool" }
    assert_equal %w[call_0 call_1 call_2 call_3], answers.map { |m| m["tool_call_id"] }
    assert(answers.all? { |m| JSON.parse(m["content"]).key?("error") })
  end

  def test_openai_query_answers_get_tokens_errors
    doc = NLP_SM.read("Hello world")
    long_text = "x" * 50
    responses = [[200, tool_calls_response(["get_tokens", '{"text": null}'], ["get_tokens", { text: long_text }.to_json],
                                           ["get_tokens", { text: "Dogs bark" }.to_json])],
                 [200, OPENAI_OK]]
    max_length = NLP_SM.py_nlp.max_length
    NLP_SM.py_nlp.max_length = 10
    begin
      result, requests = openai_query_requests(doc, responses)
    ensure
      NLP_SM.py_nlp.max_length = max_length
    end
    assert_equal "ok", result
    answers = requests[1]["messages"].select { |m| m["role"] == "tool" }.map { |m| JSON.parse(m["content"]) }
    assert(answers[0..1].all? { |a| a.is_a?(Hash) && a.key?("error") })
    assert_equal %w[Dogs bark], answers[2].map { |t| t["surface"] }
  end

  def test_openai_query_stops_at_tool_call_depth
    doc = NLP_SM.read("Hello world")
    calls = tool_calls_response(["get_tokens", "{}"])
    last = tool_calls_response(["get_tokens", "{}"])
    last["choices"][0]["message"]["content"] = "done"
    result = nil
    requests = nil
    with_stub_llm_server([[200, calls], [200, last]]) do |port, reqs|
      client = Spacy::OpenAIClient.new(access_token: "dummy", base_url: "http://127.0.0.1:#{port}/v1")
      Spacy::OpenAIClient.stub :new, client do
        result = doc.openai_query(access_token: "dummy", prompt: "Analyze.", max_tool_call_depth: 1)
      end
      requests = reqs
    end
    assert_equal "done", result
    assert_equal 2, requests.size
    refute requests[1].key?("tools")
  end

  def test_openai_query_returns_nil_without_choices
    result, = openai_query_requests(NLP_SM.read("Hello world"), [[200, { "choices" => [] }]])
    assert_nil result
  end

  # Runs one rate-limited request followed by a success and returns the
  # seconds the client waited in between, without actually waiting.
  def retry_wait_for(retry_after)
    chat_response = { "choices" => [{ "message" => { "content" => "ok" } }] }
    waits = []
    with_stub_llm_server([[429, {}, { "Retry-After" => retry_after }], [200, chat_response]]) do |port|
      client = Spacy::OpenAIClient.new(access_token: "dummy",
                                       base_url: "http://127.0.0.1:#{port}/v1")
      client.stub :sleep, ->(seconds) { waits << seconds } do
        client.chat(model: "stub-model", messages: [{ role: "user", content: "hi" }])
      end
    end
    assert_equal 1, waits.size
    waits.first
  end

  def test_llm_client_honors_retry_after_seconds
    assert_equal 2.0, retry_wait_for("2")
  end

  def test_llm_client_caps_retry_after
    limit = Spacy::LLMClientBase::MAX_RETRY_DELAY
    assert_equal limit, retry_wait_for((limit * 100).to_s)
  end

  def test_llm_client_accepts_retry_after_http_date
    limit = Spacy::LLMClientBase::MAX_RETRY_DELAY
    assert_equal limit, retry_wait_for((Time.now + limit * 100).httpdate)
    assert_equal 0, retry_wait_for((Time.now - 3600).httpdate)
    # An HTTP date has whole seconds, so ten seconds ahead is just over nine
    assert_in_delta 9.5, retry_wait_for((Time.now + 10).httpdate), 0.6
  end

  def test_llm_client_backs_off_on_invalid_retry_after
    base = Spacy::LLMClientBase::BASE_RETRY_DELAY
    %w[-1 0x20 1e1 soon].each do |value|
      assert_in_delta base + 0.25, retry_wait_for(value), 0.25, "Retry-After: #{value}"
    end
  end

  def test_llm_api_error_masks_api_key
    key = "secret-key-for-error-test"
    body = { "error" => { "message" => "Incorrect API key provided: #{key}" } }
    with_stub_llm_server([[401, body], [401, body]]) do |port|
      base_url = "http://127.0.0.1:#{port}/v1"
      error = assert_raises(Spacy::LLMClientBase::APIError) do
        Spacy::OpenAIClient.new(access_token: key, base_url: base_url)
                           .chat(model: "stub-model", messages: [{ role: "user", content: "hi" }])
      end
      refute_includes error.message, key
      refute_includes error.response_body.to_s, key

      _out, err = capture_io do
        assert_nil Spacy::OpenAIHelper.new(access_token: key, base_url: base_url).chat(user: "hi")
      end
      assert_includes err, "Incorrect API key provided"
      refute_includes err, key
    end
  end

  def test_llm_inspect_omits_base_url_credentials
    client = Spacy::OpenAIClient.new(access_token: "dummy",
                                     base_url: "https://user:url-password@example.com/url-token/v1")
    assert_includes client.inspect, "https://example.com:443"
    %w[url-password url-token].each { |secret| refute_includes client.inspect, secret }
  end

  def test_llm_inspect_omits_api_key
    key = "secret-key-for-inspect-test"
    objects = [
      Spacy::OpenAIClient.new(access_token: key),
      Spacy::AnthropicClient.new(access_token: key),
      Spacy::OpenAIHelper.new(access_token: key),
      Spacy::AnthropicHelper.new(access_token: key)
    ]
    objects.each do |object|
      refute_includes object.inspect, key
      refute_includes object.pretty_inspect, key
    end
  end

  def test_doc_inspect_omits_api_key_after_openai_call
    key = "secret-key-for-inspect-test"
    doc = NLP_SM.read("Hello")
    client = Object.new
    def client.chat(**_opts) = raise(Spacy::OpenAIClient::APIError, "stubbed")
    Spacy::OpenAIClient.stub :new, client do
      capture_io { doc.openai_completion(access_token: key) }
    end
    refute_includes doc.inspect, key
  end

  def test_openai_client_retries_without_rejected_params
    rejection = ->(param) { { "error" => { "message" => "Unsupported parameter: '#{param}' is not supported." } } }
    responses = [[400, rejection.call("temperature")], [400, rejection.call("reasoning_effort")], [200, OPENAI_OK]]
    with_stub_llm_server(responses) do |port, requests|
      client = Spacy::OpenAIClient.new(access_token: "dummy",
                                       base_url: "http://127.0.0.1:#{port}/v1")
      response = nil
      capture_io do
        response = client.chat(model: "stub-model", temperature: 0.7, reasoning_effort: "none",
                               messages: [{ role: "user", content: "hi" }])
      end
      assert_equal "ok", response.dig("choices", 0, "message", "content")
      assert_equal [%w[reasoning_effort temperature], %w[reasoning_effort], []],
                   requests.map { |r| (r.keys & %w[temperature reasoning_effort]).sort }
    end
  end

  def test_anthropic_client_custom_base_url
    api_response = { "content" => [{ "type" => "text", "text" => "claude stub" }], "stop_reason" => "end_turn" }
    with_stub_llm_server([[200, api_response]]) do |port|
      client = Spacy::AnthropicClient.new(access_token: "dummy",
                                          base_url: "http://127.0.0.1:#{port}/v1")
      response = client.messages(model: "stub-model", messages: [{ role: "user", content: "hi" }])
      assert_equal "claude stub", response["content"][0]["text"]
    end
  end

  def test_anthropic_helper_warns_on_truncation_and_returns_nil_for_invalid_json
    api_response = { "content" => [{ "type" => "text", "text" => '{"incomplete":' }],
                     "stop_reason" => "max_tokens" }
    with_stub_llm_server([[200, api_response]]) do |port|
      helper = Spacy::AnthropicHelper.new(access_token: "dummy",
                                          base_url: "http://127.0.0.1:#{port}/v1")
      result = :unset
      _out, err = capture_io do
        result = helper.chat(user: "hi", schema: { type: "object" })
      end
      assert_nil result
      assert_match(/truncated/, err)
      assert_match(/not valid JSON/, err)
    end
  end

  def test_openai_helper_warns_on_truncation_and_returns_nil_for_invalid_json
    chat_response = { "choices" => [{ "finish_reason" => "length",
                                      "message" => { "content" => '{"incomplete":' } }] }
    with_stub_llm_server([[200, chat_response]]) do |port|
      helper = Spacy::OpenAIHelper.new(access_token: "dummy",
                                       base_url: "http://127.0.0.1:#{port}/v1")
      result = :unset
      _out, err = capture_io do
        result = helper.chat(user: "hi", schema: { type: "object" })
      end
      assert_nil result
      assert_match(/truncated/, err)
      assert_match(/not valid JSON/, err)
    end
  end

  # ============================
  # Anthropic integration (ANTHROPIC_API_KEY required)
  # ============================

  def test_with_llm_anthropic_chat
    skip "ANTHROPIC_API_KEY not set" unless ENV["ANTHROPIC_API_KEY"]

    result = NLP_SM.with_llm(provider: :anthropic) do |ai|
      ai.chat(user: "Say 'hello' and nothing else.")
    end
    assert_instance_of String, result
    assert result.length > 0
  end

  def test_with_llm_anthropic_chat_schema
    skip "ANTHROPIC_API_KEY not set" unless ENV["ANTHROPIC_API_KEY"]

    schema = {
      type: "object",
      properties: { greeting: { type: "string" } },
      required: ["greeting"],
      additionalProperties: false
    }
    result = NLP_SM.with_llm(provider: :anthropic) do |ai|
      ai.chat(user: "Greet me in one word.", schema: schema)
    end
    assert_instance_of Hash, result
    assert_instance_of String, result["greeting"]
  end

end
