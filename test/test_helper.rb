# frozen_string_literal: true

$VERBOSE = false

require_relative "../lib/ruby-spacy"

require "minitest/autorun"
require "minitest/mock"
require "pp"

NLP_SM = Spacy::Language.new("en_core_web_sm")
