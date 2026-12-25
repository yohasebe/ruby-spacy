# Change Log

## Unreleased
### Changed
- Loading a model or processing text on a thread other than the one that loaded ruby-spacy raises a `ThreadError` instead of hanging or crashing the process

## 0.9.0 - 2026-12-25
### Added
- Ruby-style predicates in `Token` and `Lexeme` — `stopword?`, `alpha?`, `number_like?`, and others for spaCy's `is_*`, `has_*`, and `like_*`
- `vector?` in `Doc` and `Span`, and `Doc#annotation?`
- `Doc#token_table` and `Span#token_table` — read several attributes of all tokens at once
- Block form of `Language#pipe` — yields each doc as it is processed
- `DocBin` — store many docs in one compact file

## 0.8.0 - 2026-11-28
### Added
- `path:` in `syntax_tree` — draws the route between two tokens in a heavier line
- `reasoning_effort:` for OpenAI and `effort:` for Anthropic, per block or per call

### Changed
- Default models are now `gpt-6-luna` and `claude-sonnet-5-5`; the previous default `gpt-5-mini` is retired on 2026-12-11
- Default output limit raised to 4000 tokens, since reasoning counts toward it
- Syntax trees line up the words on the bottom row; `leaf_align: "off", leafstyle: "nothing"` restores the previous drawing
- `syntax_tree` requires rsyntaxtree 2.10.0 or later
- Models that reject `reasoning_effort` are retried without it, as with `temperature`

### Fixed
- API keys no longer appear in `inspect` output or error messages
- `Retry-After` waits are capped at 60 seconds and HTTP dates are honored
- `openai_query` answers every tool call, and `get_tokens` analyzes the text the model asks about
- Syntax tree options given as Symbols, `corner_label`, and `direction: "ltr"` for right-to-left languages work as documented

## 0.7.0 - 2026-09-03
### Added
- `Doc#syntax_tree` and `Span#syntax_tree` — render a parse as rsyntaxtree notation, SVG, PNG, PDF, TikZ, or JSON
- `Language.new(py_nlp:)` — wrap a Python pipeline built elsewhere, such as one from spacy-stanza
- `docs/syntax_trees.md` — a gallery of syntax trees in six languages

## 0.6.0 - 2026-08-31
### Added
- `:label` in `Matcher#match` results — the label string of the matched pattern

### Changed
- PyCall 1.5.3 or later is required; earlier versions can freeze threaded applications
- Minimum Ruby version raised to 3.2
- The `numpy` gem is no longer a dependency
- `terminal-table` requirement relaxed to `>= 3.0, < 5`
- A `Language` no longer keeps its pipeline alive until the process exits
- README documents that all spaCy calls must come from the thread that initialized PyCall

### Deprecated
- `Language#spacy_nlp_id` — use `#py_nlp` instead

### Fixed
- `Language.new(timeout:)` now times out; `timeout: nil` waits indefinitely
- `Matcher#match` returns the correct `:match_id` for every label
- Large integer attributes such as `Token#orth` and `Token#rank` are no longer corrupted

## 0.5.0 - 2026-07-21
### Added
- `Language#with_llm(provider:)` — block API for `:openai`, `:anthropic`, and `:ollama`
- `AnthropicHelper` and `AnthropicClient` — Anthropic Messages API support (requires `ANTHROPIC_API_KEY`)
- `base_url:` for the OpenAI client and helper — works with any OpenAI-compatible server
- `schema:` in `chat` — Structured Outputs on both providers, returned as a parsed Hash
- Examples in `examples/llm/`

### Changed
- `temperature` is sent only when given (previously 0.7 by default); a model that rejects it is retried without it
- Truncated responses emit a warning; with `schema:`, unparseable JSON returns nil instead of raising
- LLM error messages go to stderr instead of stdout
- Default model names are public constants: `OpenAIClient::DEFAULT_MODEL`, `OpenAIClient::DEFAULT_EMBEDDINGS_MODEL`, `AnthropicClient::DEFAULT_MODEL`

## 0.4.1 - 2026-07-19
### Fixed
- Packaged files are world-readable, so the gem works after `sudo gem install`

## 0.4.0 - 2026-02-23
### Added
- `Language#with_openai` — block API with `OpenAIHelper`
- `Doc#linguistic_summary` — spaCy analysis as JSON
- `Token#idx`, `Span#text`, `Span#to_s`, and `Language#memory_zone` (spaCy 3.8+)

### Changed
- `Language.new` validates the model name
- OpenAI client retries on 429 and supports `dimensions:` and `response_format:`
- `openai_query` limits the depth of tool calls
- `respond_to?` reports the Python methods each wrapper forwards
- `base64` gem added as a dependency (required for Ruby 3.4+)

### Fixed
- `Doc#ents` returns `Span` objects instead of raw Python objects

## 0.3.0 - 2025-01-06
### Added
- Ruby 4.0 support
- `Doc#to_bytes` and `Doc.from_bytes` — serialize and restore documents
- `PhraseMatcher` and `Language#phrase_matcher`

### Changed
- The `ruby-openai` gem is replaced by a built-in OpenAI client
- Default OpenAI model is now `gpt-5-mini`, and the embeddings model `text-embedding-3-small`
- `max_tokens:` is renamed `max_completion_tokens:`; the old name still works
- `fiddle` gem added as a dependency (required for Ruby 4.0)

## 0.2.4 - 2024-12-11
### Changed
- `Language.new` retries when loading the model fails

## 0.2.3 - 2024-08-27
### Added
- `timeout:` in `Language.new`

### Changed
- Default OpenAI model is now `gpt-4o-mini`

## 0.2.0 - 2022-10-02
### Added
- spaCy 3.7.0 support
- `Doc#openai_query`, `Doc#openai_completion`, and `Doc#openai_embeddings`

## 0.1.4.1 - 2021-07-06
### Changed
- `Language#most_similar` returns hash-based objects that accept method calls

## 0.1.4 - 2021-06-26
### Added
- `Spacy::Lexeme` class

## 0.1.3 - 2021-06-26
### Changed
- No user-facing changes

## 0.1.2 - 2021-06-26
### Added
- `Token#morpheme`

## 0.1.1 - 2021-06-26
### Changed
- Gem description corrected

## 0.1.0 - 2021-06-26
- Initial release
