# frozen_string_literal: true

# add path to ruby-spacy lib to load path
$LOAD_PATH.unshift(File.expand_path("../../lib", __dir__))

require "ruby-spacy"
require "terminal-table"

nlp = Spacy::Language.new("ja_core_news_lg")
doc = nlp.read("ソニーは1979年にウォークマンを33,000円で発売した。")

headings = %w[text lemma pos tag dep]
rows = []

doc.each do |token|
  rows << [token.text, token.lemma, token.pos, token.tag, token.dep]
end

table = Terminal::Table.new rows: rows, headings: headings
puts table

# +--------------+--------------+-------+--------------------------+----------+
# | text         | lemma        | pos   | tag                      | dep      |
# +--------------+--------------+-------+--------------------------+----------+
# | ソニー       | ソニー       | PROPN | 名詞-固有名詞-一般       | nsubj    |
# | は           | は           | ADP   | 助詞-係助詞              | case     |
# | 1979         | 1979         | NUM   | 名詞-数詞                | nummod   |
# | 年           | 年           | NOUN  | 名詞-普通名詞-助数詞可能 | obl      |
# | に           | に           | ADP   | 助詞-格助詞              | case     |
# | ウォークマン | ウォークマン | NOUN  | 名詞-普通名詞-一般       | obj      |
# | を           | を           | ADP   | 助詞-格助詞              | case     |
# | 33,000       | 33,000       | NOUN  | 名詞-数詞                | compound |
# | 円           | 円           | NOUN  | 名詞-普通名詞-助数詞可能 | obl      |
# | で           | で           | ADP   | 助詞-格助詞              | case     |
# | 発売         | 発売         | VERB  | 名詞-普通名詞-サ変可能   | ROOT     |
# | し           | する         | AUX   | 動詞-非自立可能          | aux      |
# | た           | た           | AUX   | 助動詞                   | aux      |
# | 。           | 。           | PUNCT | 補助記号-句点            | punct    |
# +--------------+--------------+-------+--------------------------+----------+
