# frozen_string_literal: true

# add path to ruby-spacy lib to load path
$LOAD_PATH.unshift(File.expand_path("../../lib", __dir__))

require "ruby-spacy"
require "terminal-table"

nlp = Spacy::Language.new("ja_core_news_lg")

tokyo = nlp.get_lexeme("東京")
japan = nlp.get_lexeme("日本")
france = nlp.get_lexeme("フランス")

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

# +------+----------------+--------+
# | rank | text           | score  |
# +------+----------------+--------+
# | 1    | パリ           | 0.7377 |
# | 2    | フランス       | 0.7222 |
# | 3    | 東京           | 0.6698 |
# | 4    | ストラスブール | 0.6316 |
# | 5    | リヨン         | 0.5939 |
# | 6    | Paris          | 0.5744 |
# | 7    | ベルギー       | 0.5683 |
# | 8    | ニース         | 0.5679 |
# | 9    | アルザス       | 0.5645 |
# | 10   | 南仏           | 0.5548 |
# | 11   | ロンドン       | 0.5525 |
# | 12   | モンマルトル   | 0.5453 |
# | 13   | ブローニュ     | 0.5338 |
# | 14   | トゥールーズ   | 0.5276 |
# | 15   | バスティーユ   | 0.5213 |
# | 16   | フランス人     | 0.5194 |
# | 17   | ロレーヌ       | 0.5148 |
# | 18   | モンパルナス   | 0.5137 |
# | 19   | 渡仏           | 0.5131 |
# | 20   | イタリア       | 0.5127 |
# +------+----------------+--------+
