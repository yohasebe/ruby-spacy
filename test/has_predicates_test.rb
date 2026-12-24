# frozen_string_literal: true

require "test_helper"

class HasPredicatesTest < Minitest::Test
  def test_vector_predicate_matches_spacy
    doc = NLP_SM.read("dog cat banana")
    span = doc[0..1]
    token = doc[0]
    lexeme = token.lexeme

    assert_equal doc.py_doc.has_vector, doc.vector?
    assert_equal span.py_span.has_vector, span.vector?
    assert_equal token.py_token.has_vector, token.vector?
    assert_equal lexeme.py_lexeme.has_vector, lexeme.vector?
  end

  def test_annotation_predicate_matches_spacy
    doc = NLP_SM.read("This is a sentence.")
    blank = Spacy::Language.new(py_nlp: Spacy::PySpacy.blank("en")).read("Hello world")

    assert doc.annotation?("DEP")
    assert doc.annotation?("SENT_START")
    refute blank.annotation?("DEP")
    refute blank.annotation?("SENT_START")

    assert_equal doc.py_doc.has_annotation("DEP"), doc.annotation?("DEP")
    assert_equal doc.py_doc.has_annotation("TAG", require_complete: true),
                 doc.annotation?("TAG", require_complete: true)
    assert_equal blank.py_doc.has_annotation("DEP", require_complete: true),
                 blank.annotation?("DEP", require_complete: true)
  end

  def test_annotation_predicate_can_require_complete_annotation
    doc = Spacy::Language.new(py_nlp: Spacy::PySpacy.blank("en")).read("Hello world")
    doc[0].py_token.tag_ = "NN"

    assert doc.annotation?("TAG")
    refute doc.annotation?("TAG", require_complete: true)
  end

  def test_head_dep_and_morph_predicates_match_spacy
    doc = NLP_SM.read("Apple is looking at buying a startup.")
    blank = Spacy::Language.new(py_nlp: Spacy::PySpacy.blank("en")).read("Hello world")

    doc.tokens.each do |token|
      assert_equal token.py_token.has_head, token.head?
      assert_equal token.py_token.has_dep, token.dep?
      assert_equal token.py_token.has_morph, token.morph?
    end

    assert doc[0].dep?
    refute blank.tokens.first.dep?
    refute blank.tokens.first.morph?
    assert_equal blank.tokens.first.py_token.has_head, blank.tokens.first.head?
  end

  def test_morphology_uses_morph_predicate
    tagged = NLP_SM.read("I like New York.")
    blank = Spacy::Language.new(py_nlp: Spacy::PySpacy.blank("en")).read("Hello world")

    assert tagged[1].morph?
    assert_equal tagged[1].py_token.morph.to_dict, tagged[1].morphology
    refute blank.tokens.first.morph?
    assert_equal({}, blank.tokens.first.morphology)
    assert_equal "", blank.tokens.first.morphology(hash: false)
  end
end
