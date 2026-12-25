# frozen_string_literal: true

# add path to ruby-spacy lib to load path
$LOAD_PATH.unshift(File.expand_path("../../lib", __dir__))

require "ruby-spacy"
require "terminal-table"

nlp = Spacy::Language.new("en_core_web_sm")
texts = ["Apple bought a startup.", "She visited three towns."]

# Process the texts one by one and collect the docs in compact form
doc_bin = Spacy::DocBin.new
nlp.pipe(texts) { |doc| doc_bin << doc }

# The bytes can be written to a file with File.binwrite
bytes = doc_bin.to_bytes

headings = ["text", "lemma", "pos", "stopword?", "head"]
rows = []

Spacy::DocBin.from_bytes(bytes).docs(nlp) do |doc|
  # Read the attributes of all tokens at once
  rows.concat(doc.token_table(:text, :lemma, :pos, :stopword?, "head.text"))
end

table = Terminal::Table.new rows: rows, headings: headings
puts table

# +---------+---------+-------+-----------+---------+
# | text    | lemma   | pos   | stopword? | head    |
# +---------+---------+-------+-----------+---------+
# | Apple   | Apple   | PROPN | false     | bought  |
# | bought  | buy     | VERB  | false     | bought  |
# | a       | a       | DET   | true      | startup |
# | startup | startup | NOUN  | false     | bought  |
# | .       | .       | PUNCT | false     | bought  |
# | She     | she     | PRON  | true      | visited |
# | visited | visit   | VERB  | false     | visited |
# | three   | three   | NUM   | true      | towns   |
# | towns   | town    | NOUN  | false     | visited |
# | .       | .       | PUNCT | false     | visited |
# +---------+---------+-------+-----------+---------+
