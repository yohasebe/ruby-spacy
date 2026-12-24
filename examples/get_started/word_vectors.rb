# frozen_string_literal: true

# add path to ruby-spacy lib to load path
$LOAD_PATH.unshift(File.expand_path("../../lib", __dir__))

require "ruby-spacy"
require "terminal-table"

nlp = Spacy::Language.new("en_core_web_lg")
doc = nlp.read("dog cat banana afskfsd")

headings = %w[text vector? vector_norm oov?]
rows = []

doc.each do |token|
  rows << [token.text, token.vector?, token.vector_norm, token.oov?]
end

table = Terminal::Table.new rows: rows, headings: headings
puts table

# +---------+------------+-------------------+--------+
# | text    | vector?    | vector_norm       | oov?   |
# +---------+------------+-------------------+--------+
# | dog     | true       | 7.033673286437988 | false  |
# | cat     | true       | 6.680818557739258 | false  |
# | banana  | true       | 6.700014114379883 | false  |
# | afskfsd | false      | 0.0               | true   |
# +---------+------------+-------------------+--------+
