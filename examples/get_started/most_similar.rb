# frozen_string_literal: true

# add path to ruby-spacy lib to load path
$LOAD_PATH.unshift(File.expand_path("../../lib", __dir__))

require "ruby-spacy"
require "terminal-table"

nlp = Spacy::Language.new("en_core_web_lg")

tokyo = nlp.get_lexeme("Tokyo")
japan = nlp.get_lexeme("Japan")
france = nlp.get_lexeme("France")

query = tokyo.vector - japan.vector + france.vector

headings = %w[rank text score]
rows = []

results = nlp.most_similar(query, 20)
results.each_with_index do |lexeme, i|
  index = (i + 1).to_s
  rows << [index, lexeme.text, lexeme.score]
end

table = Terminal::Table.new rows: rows, headings: headings
puts table

# +------+-------------+--------+
# | rank | text        | score  |
# +------+-------------+--------+
# | 1    | FRANCE      | 0.8347 |
# | 2    | PARIS       | 0.7704 |
# | 3    | TOULOUSE    | 0.6382 |
# | 4    | MARSEILLE   | 0.6371 |
# | 5    | BORDEAUX    | 0.6096 |
# | 6    | PRAGUE      | 0.6075 |
# | 7    | SWITZERLAND | 0.6068 |
# | 8    | MONTREAL    | 0.6014 |
# | 9    | EUrope      | 0.599  |
# | 10   | LYON        | 0.5985 |
# | 11   | SPAIN       | 0.5952 |
# | 12   | LUXEMBOURG  | 0.5901 |
# | 13   | BELGIUM     | 0.5841 |
# | 14   | CANNES      | 0.5802 |
# | 15   | marrakech   | 0.5755 |
# | 16   | ITALY       | 0.5752 |
# | 17   | MONTPELLIER | 0.5746 |
# | 18   | MAROC       | 0.5728 |
# | 19   | TOKYO       | 0.5727 |
# | 20   | BARCELONA   | 0.5726 |
# +------+-------------+--------+
