# frozen_string_literal: true

# add path to ruby-spacy lib to load path
$LOAD_PATH.unshift(File.expand_path("../../lib", __dir__))

require "ruby-spacy"
require "terminal-table"

nlp = Spacy::Language.new("en_core_web_sm")
doc = nlp.read("Apple is looking at buying a U.K. startup for $1 billion")

headings = %w[text lemma pos tag dep shape alpha? stopword?]
rows = []

doc.each do |token|
  rows << [token.text, token.lemma, token.pos, token.tag, token.dep, token.shape, token.alpha?, token.stopword?]
end

table = Terminal::Table.new rows: rows, headings: headings
puts table

# +---------+---------+-------+-----+----------+-------+--------+-----------+
# | text    | lemma   | pos   | tag | dep      | shape | alpha? | stopword? |
# +---------+---------+-------+-----+----------+-------+--------+-----------+
# | Apple   | Apple   | PROPN | NNP | nsubj    | Xxxxx | true   | false     |
# | is      | be      | AUX   | VBZ | aux      | xx    | true   | true      |
# | looking | look    | VERB  | VBG | ROOT     | xxxx  | true   | false     |
# | at      | at      | ADP   | IN  | prep     | xx    | true   | true      |
# | buying  | buy     | VERB  | VBG | pcomp    | xxxx  | true   | false     |
# | a       | a       | DET   | DT  | det      | x     | true   | true      |
# | U.K.    | U.K.    | PROPN | NNP | dobj     | X.X.  | false  | false     |
# | startup | startup | NOUN  | NN  | advcl    | xxxx  | true   | false     |
# | for     | for     | ADP   | IN  | prep     | xxx   | true   | true      |
# | $       | $       | SYM   | $   | quantmod | $     | false  | false     |
# | 1       | 1       | NUM   | CD  | compound | d     | false  | false     |
# | billion | billion | NUM   | CD  | pobj     | xxxx  | true   | false     |
# +---------+---------+-------+-----+----------+-------+--------+-----------+
