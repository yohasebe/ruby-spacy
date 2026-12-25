# frozen_string_literal: true

require_relative "test_helper"

class ThreadCheckTest < Minitest::Test
  TEXT = "Apple bought a startup."

  def assert_thread_error
    error = Thread.new do
      yield
      nil
    rescue StandardError => e
      e
    end.value
    assert_instance_of ThreadError, error
    assert_match(/thread that loaded ruby-spacy/, error.message)
  end

  def test_loading_a_model
    assert_thread_error { Spacy::Language.new("en_core_web_sm") }
  end

  def test_processing_text
    assert_thread_error { NLP_SM.read(TEXT) }
    assert_thread_error { NLP_SM.pipe([TEXT]) }
    assert_thread_error { NLP_SM.pipe([TEXT]) { |doc| doc } }
  end

  def test_matching
    doc = NLP_SM.read(TEXT)
    matcher = NLP_SM.matcher
    phrase_matcher = NLP_SM.phrase_matcher
    assert_thread_error { matcher.match(doc) }
    assert_thread_error { phrase_matcher.add("LABEL", ["Apple"]) }
    assert_thread_error { phrase_matcher.match(doc) }
  end

  def test_restoring_docs
    doc = NLP_SM.read(TEXT)
    bytes = doc.to_bytes
    doc_bin = Spacy::DocBin.new
    doc_bin << doc
    assert_thread_error { Spacy::Doc.from_bytes(NLP_SM, bytes) }
    assert_thread_error { doc_bin.docs(NLP_SM) }
  end

  def test_fibers_of_the_loading_thread_are_allowed
    assert_equal TEXT, Fiber.new { NLP_SM.read(TEXT).text }.resume
  end
end
