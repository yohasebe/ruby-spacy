# frozen_string_literal: true

require "test_helper"

class PredicateMethodsTest < Minitest::Test
  TOKEN_PREDICATES = {
    alpha?: :is_alpha,
    ascii?: :is_ascii,
    digit?: :is_digit,
    lower?: :is_lower,
    upper?: :is_upper,
    title?: :is_title,
    punct?: :is_punct,
    space?: :is_space,
    bracket?: :is_bracket,
    quote?: :is_quote,
    left_punct?: :is_left_punct,
    right_punct?: :is_right_punct,
    currency?: :is_currency,
    stopword?: :is_stop,
    oov?: :is_oov,
    vector?: :has_vector,
    number_like?: :like_num,
    url_like?: :like_url,
    email_like?: :like_email
  }.freeze

  TOKEN_ONLY_PREDICATES = {
    sent_start?: :is_sent_start,
    sent_end?: :is_sent_end
  }.freeze

  def test_it_filters_out_stopwords_using_native_methods
    doc = NLP_SM.read("She is at the park.")
    result = doc.tokens.reject(&:stopword?)
    assert_equal %w[park .], result.map(&:text)
  end

  def test_token_character_and_casing_predicates
    doc = NLP_SM.read("Hello WORLD Title 123")
    hello, world, title, digits = doc.tokens

    assert hello.alpha?
    refute digits.alpha?

    assert hello.ascii?
    refute NLP_SM.read("caf\u00e9").tokens.first.ascii?

    assert digits.digit?
    refute hello.digit?

    assert NLP_SM.read("hello").tokens.first.lower?
    refute hello.lower?

    assert world.upper?
    refute hello.upper?

    assert title.title?
    refute world.title?
  end

  def test_token_punctuation_and_whitespace_predicates
    doc = NLP_SM.read(%q{Hi (there) "yes" $})
    tokens = doc.tokens.to_h { |token| [token.text, token] }

    assert tokens["("].punct?
    refute tokens["Hi"].punct?

    space = NLP_SM.read("Hello  world").tokens[1]
    assert_equal " ", space.text
    assert space.space?
    refute tokens["Hi"].space?

    assert tokens["("].bracket?
    assert tokens[")"].bracket?
    refute tokens["Hi"].bracket?

    assert tokens['"'].quote?
    refute tokens["Hi"].quote?

    assert tokens["("].left_punct?
    refute tokens[")"].left_punct?

    assert tokens[")"].right_punct?
    refute tokens["("].right_punct?

    assert tokens["$"].currency?
    refute tokens["Hi"].currency?
  end

  def test_like_predicates
    ten, url, email, word = NLP_SM.read("ten https://example.com user@example.com park").tokens

    [ten, ten.lexeme].each do |item|
      assert item.number_like?
      refute item.digit?
    end
    [url, url.lexeme].each { |item| assert item.url_like? }
    [email, email.lexeme].each { |item| assert item.email_like? }
    [word, word.lexeme].each do |item|
      refute item.number_like?
      refute item.url_like?
      refute item.email_like?
    end
  end

  def test_token_linguistic_predicates
    stop_doc = NLP_SM.read("She is at the park.")
    sent_doc = NLP_SM.read("This is one. This is two.")

    assert stop_doc[1].stopword?
    refute stop_doc[4].stopword?

    assert_equal true, sent_doc[0].sent_start?
    assert_equal false, sent_doc[1].sent_start?
    assert_equal true, sent_doc[4].sent_start?

    assert_equal false, sent_doc[2].sent_end?
    assert_equal true, sent_doc[3].sent_end?
    assert_equal true, sent_doc[-1].sent_end?

    assert_includes [true, false], sent_doc[0].oov?
  end

  def test_token_sentence_predicates_match_spacy_when_boundaries_are_unknown
    nlp = Spacy::Language.new(py_nlp: Spacy::PySpacy.blank("en"))
    doc = nlp.read("Hello world. Next.")

    assert_equal true, doc[0].sent_start?
    assert_nil doc[1].sent_start?
    assert_nil doc[1].sent_end?
    assert_equal true, doc[-1].sent_end?

    doc.tokens.each do |token|
      assert_equal_or_nil token.py_token.is_sent_start, token.sent_start?
      assert_equal_or_nil token.py_token.is_sent_end, token.sent_end?
    end
  end

  def test_token_ancestor_predicate
    doc = NLP_SM.read("I like New York.")
    like = doc[1]
    york = doc[3]
    new_token = doc[2]

    assert like.ancestor?(york)
    assert like.ancestor?(new_token)
    refute york.ancestor?(like)
    refute new_token.ancestor?(york)
    refute like.ancestor?(like)
    assert_equal like.py_token.is_ancestor(york.py_token), like.ancestor?(york)
  end

  def test_token_predicates_delegate_to_spacy
    doc = NLP_SM.read(%q{Hello WORLD Title 123 $ ( " . café ten 10 https://example.com user@example.com})
    space_doc = NLP_SM.read("Hello  world")

    (doc.tokens + space_doc.tokens).each do |token|
      TOKEN_PREDICATES.each do |ruby_name, python_name|
        assert_equal token.py_token.public_send(python_name), token.public_send(ruby_name),
                     "#{token.text.inspect} #{ruby_name}"
      end
      TOKEN_ONLY_PREDICATES.each do |ruby_name, python_name|
        assert_equal token.py_token.public_send(python_name), token.public_send(ruby_name),
                     "#{token.text.inspect} #{ruby_name}"
      end
    end
  end

  def test_lexeme_predicates_match_spacy_api
    samples = {
      "Hello" => { alpha?: true, digit?: false, stopword?: false },
      "123" => { alpha?: false, digit?: true, stopword?: false },
      "the" => { alpha?: true, digit?: false, stopword?: true },
      "$" => { currency?: true, alpha?: false },
      "(" => { bracket?: true, left_punct?: true, punct?: true },
      ")" => { bracket?: true, right_punct?: true, punct?: true },
      '"' => { quote?: true, punct?: true },
      "WORLD" => { upper?: true, lower?: false, title?: false },
      "hello" => { lower?: true, upper?: false },
      "Title" => { title?: true },
      "caf\u00e9" => { ascii?: false, alpha?: true }
    }

    samples.each do |text, expected|
      lexeme = NLP_SM.vocab(text)
      expected.each do |predicate, value|
        assert_equal value, lexeme.public_send(predicate), "#{text.inspect} #{predicate}"
      end

      TOKEN_PREDICATES.each do |ruby_name, python_name|
        assert_equal lexeme.py_lexeme.public_send(python_name), lexeme.public_send(ruby_name),
                     "#{text.inspect} #{ruby_name}"
      end
    end
  end

  def test_lexeme_does_not_expose_token_only_predicates
    lexeme = NLP_SM.vocab("Hello")

    refute lexeme.respond_to?(:sent_start?)
    refute lexeme.respond_to?(:sent_end?)
    refute lexeme.respond_to?(:ancestor?)
    refute lexeme.respond_to?(:head?)
    refute lexeme.respond_to?(:dep?)
    refute lexeme.respond_to?(:morph?)
  end

  def assert_equal_or_nil(expected, actual)
    return assert_nil(actual) if expected.nil?

    assert_equal expected, actual
  end
end
