# frozen_string_literal: true

module Spacy
  # Boolean lexical checks for {Doc}, {Span}, {Token}, and {Lexeme}. Each
  # predicate delegates to the matching spaCy attribute. The original Python
  # names remain available through `method_missing`.
  module LexicalPredicates
    # Predicates for {Doc}, reading flags from `@py_doc`.
    module ForDoc
      # Whether a word vector is associated with the document.
      # @return [Boolean]
      def vector?
        @py_doc.has_vector
      end
    end

    # Predicates for {Span}, reading flags from `@py_span`.
    module ForSpan
      # Whether a word vector is associated with the span.
      # @return [Boolean]
      def vector?
        @py_span.has_vector
      end
    end

    # Predicates for {Token}, reading flags from `@py_token`.
    module ForToken
      # Whether a word vector is associated with the token.
      # @return [Boolean]
      def vector?
        @py_token.has_vector
      end

      # Whether the text consists purely of alphabetic letters.
      # @return [Boolean]
      def alpha?
        @py_token.is_alpha
      end

      # Whether the text consists purely of ASCII characters.
      # @return [Boolean]
      def ascii?
        @py_token.is_ascii
      end

      # Whether the text consists purely of digits.
      # @return [Boolean]
      def digit?
        @py_token.is_digit
      end

      # Whether all cased characters are lowercase.
      # @return [Boolean]
      def lower?
        @py_token.is_lower
      end

      # Whether all cased characters are uppercase.
      # @return [Boolean]
      def upper?
        @py_token.is_upper
      end

      # Whether the text follows title case.
      # @return [Boolean]
      def title?
        @py_token.is_title
      end

      # Whether the text is a punctuation mark.
      # @return [Boolean]
      def punct?
        @py_token.is_punct
      end

      # Whether the text consists purely of whitespace.
      # @return [Boolean]
      def space?
        @py_token.is_space
      end

      # Whether the text is a bracket character.
      # @return [Boolean]
      def bracket?
        @py_token.is_bracket
      end

      # Whether the text is a quotation mark.
      # @return [Boolean]
      def quote?
        @py_token.is_quote
      end

      # Whether the text is an opening/left punctuation mark.
      # @return [Boolean]
      def left_punct?
        @py_token.is_left_punct
      end

      # Whether the text is a closing/right punctuation mark.
      # @return [Boolean]
      def right_punct?
        @py_token.is_right_punct
      end

      # Whether the text is a currency symbol.
      # @return [Boolean]
      def currency?
        @py_token.is_currency
      end

      # Whether the text is part of the language's stopword list.
      # @return [Boolean]
      def stopword?
        @py_token.is_stop
      end

      # Whether the text is out-of-vocabulary (no word vector in the loaded model).
      # @return [Boolean]
      def oov?
        @py_token.is_oov
      end
    end

    # Predicates for {Lexeme}, reading flags from `@py_lexeme`.
    module ForLexeme
      # Whether a word vector is associated with the lexeme.
      # @return [Boolean]
      def vector?
        @py_lexeme.has_vector
      end

      # Whether the text consists purely of alphabetic letters.
      # @return [Boolean]
      def alpha?
        @py_lexeme.is_alpha
      end

      # Whether the text consists purely of ASCII characters.
      # @return [Boolean]
      def ascii?
        @py_lexeme.is_ascii
      end

      # Whether the text consists purely of digits.
      # @return [Boolean]
      def digit?
        @py_lexeme.is_digit
      end

      # Whether all cased characters are lowercase.
      # @return [Boolean]
      def lower?
        @py_lexeme.is_lower
      end

      # Whether all cased characters are uppercase.
      # @return [Boolean]
      def upper?
        @py_lexeme.is_upper
      end

      # Whether the text follows title case.
      # @return [Boolean]
      def title?
        @py_lexeme.is_title
      end

      # Whether the text is a punctuation mark.
      # @return [Boolean]
      def punct?
        @py_lexeme.is_punct
      end

      # Whether the text consists purely of whitespace.
      # @return [Boolean]
      def space?
        @py_lexeme.is_space
      end

      # Whether the text is a bracket character.
      # @return [Boolean]
      def bracket?
        @py_lexeme.is_bracket
      end

      # Whether the text is a quotation mark.
      # @return [Boolean]
      def quote?
        @py_lexeme.is_quote
      end

      # Whether the text is an opening/left punctuation mark.
      # @return [Boolean]
      def left_punct?
        @py_lexeme.is_left_punct
      end

      # Whether the text is a closing/right punctuation mark.
      # @return [Boolean]
      def right_punct?
        @py_lexeme.is_right_punct
      end

      # Whether the text is a currency symbol.
      # @return [Boolean]
      def currency?
        @py_lexeme.is_currency
      end

      # Whether the text is part of the language's stopword list.
      # @return [Boolean]
      def stopword?
        @py_lexeme.is_stop
      end

      # Whether the text is out-of-vocabulary (no word vector in the loaded model).
      # @return [Boolean]
      def oov?
        @py_lexeme.is_oov
      end
    end
  end
end
