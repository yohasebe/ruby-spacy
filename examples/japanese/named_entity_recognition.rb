# frozen_string_literal: true

# add path to ruby-spacy lib to load path
$LOAD_PATH.unshift(File.expand_path("../../lib", __dir__))

require "ruby-spacy"
require "terminal-table"

nlp = Spacy::Language.new("ja_core_news_lg")

sentence = "ソニーは1979年にウォークマンを33,000円で発売した。"
doc = nlp.read(sentence)

headings = %w[text start end label]
rows = []

doc.ents.each do |ent|
  rows << [ent.text, ent.start_char, ent.end_char, ent.label]
end

table = Terminal::Table.new rows: rows, headings: headings
puts table

# +--------------+-------+-----+---------+
# | text         | start | end | label   |
# +--------------+-------+-----+---------+
# | ソニー       | 0     | 3   | ORG     |
# | 1979年       | 4     | 9   | DATE    |
# | ウォークマン | 10    | 16  | PRODUCT |
# | 33,000円     | 17    | 24  | MONEY   |
# +--------------+-------+-----+---------+
