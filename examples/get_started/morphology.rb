# frozen_string_literal: true

# add path to ruby-spacy lib to load path
$LOAD_PATH.unshift(File.expand_path("../../lib", __dir__))

require "ruby-spacy"
require "terminal-table"

nlp = Spacy::Language.new("en_core_web_sm")
doc = nlp.read("Apple is looking at buying a U.K. startup for $1 billion")

headings = %w[text shape alpha? stopword? morphology]
rows = []

doc.each do |token|
  morph = token.morphology.map do |k, v|
    "#{k} = #{v}"
  end.join("\n")
  # end.join("<br />")
  rows << [token.text, token.shape, token.alpha?, token.stopword?, morph]
end

table = Terminal::Table.new rows: rows, headings: headings
puts table

# +---------+-------+--------+-----------+-----------------+
# | text    | shape | alpha? | stopword? | morphology      |
# +---------+-------+--------+-----------+-----------------+
# | Apple   | Xxxxx | true   | false     | Number = Sing   |
# | is      | xx    | true   | true      | Mood = Ind      |
# |         |       |        |           | Number = Sing   |
# |         |       |        |           | Person = 3      |
# |         |       |        |           | Tense = Pres    |
# |         |       |        |           | VerbForm = Fin  |
# | looking | xxxx  | true   | false     | Aspect = Prog   |
# |         |       |        |           | Tense = Pres    |
# |         |       |        |           | VerbForm = Part |
# | at      | xx    | true   | true      |                 |
# | buying  | xxxx  | true   | false     | Aspect = Prog   |
# |         |       |        |           | Tense = Pres    |
# |         |       |        |           | VerbForm = Part |
# | a       | x     | true   | true      | Definite = Ind  |
# |         |       |        |           | PronType = Art  |
# | U.K.    | X.X.  | false  | false     | Number = Sing   |
# | startup | xxxx  | true   | false     | Number = Sing   |
# | for     | xxx   | true   | true      |                 |
# | $       | $     | false  | false     |                 |
# | 1       | d     | false  | false     | NumType = Card  |
# | billion | xxxx  | true   | false     | NumType = Card  |
# +---------+-------+--------+-----------+-----------------+
