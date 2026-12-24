# frozen_string_literal: true

module Spacy
  # Boolean lexical checks shared by {Token} and {Lexeme}. Each predicate
  # delegates to the matching spaCy attribute of the object returned by the
  # including class's private `py_object` method. The original Python names
  # remain available through `method_missing`.
  module LexicalPredicates
    # Whether a word vector is associated with the word. For a {Token}, spaCy
    # uses the doc's tensor, if there is one, when the vocabulary has no vectors.
    # @return [Boolean]
    def vector?
      py_object.has_vector
    end

    # Whether the text consists purely of alphabetic letters.
    # @return [Boolean]
    def alpha?
      py_object.is_alpha
    end

    # Whether the text consists purely of ASCII characters.
    # @return [Boolean]
    def ascii?
      py_object.is_ascii
    end

    # Whether the text consists purely of digits.
    # @return [Boolean]
    def digit?
      py_object.is_digit
    end

    # Whether all cased characters are lowercase.
    # @return [Boolean]
    def lower?
      py_object.is_lower
    end

    # Whether all cased characters are uppercase.
    # @return [Boolean]
    def upper?
      py_object.is_upper
    end

    # Whether the text follows title case.
    # @return [Boolean]
    def title?
      py_object.is_title
    end

    # Whether the text is a punctuation mark.
    # @return [Boolean]
    def punct?
      py_object.is_punct
    end

    # Whether the text consists purely of whitespace.
    # @return [Boolean]
    def space?
      py_object.is_space
    end

    # Whether the text is a bracket character.
    # @return [Boolean]
    def bracket?
      py_object.is_bracket
    end

    # Whether the text is a quotation mark.
    # @return [Boolean]
    def quote?
      py_object.is_quote
    end

    # Whether the text is an opening/left punctuation mark.
    # @return [Boolean]
    def left_punct?
      py_object.is_left_punct
    end

    # Whether the text is a closing/right punctuation mark.
    # @return [Boolean]
    def right_punct?
      py_object.is_right_punct
    end

    # Whether the text is a currency symbol.
    # @return [Boolean]
    def currency?
      py_object.is_currency
    end

    # Whether the text is part of the language's stopword list.
    # @return [Boolean]
    def stopword?
      py_object.is_stop
    end

    # Whether the word is missing from the vocabulary's vector table. Both
    # this and {#vector?} can be true for a {Token} whose vector comes from the
    # doc's tensor.
    # @return [Boolean]
    def oov?
      py_object.is_oov
    end

    # Whether the text resembles a number, including number words such as "ten" in English.
    # @return [Boolean]
    def number_like?
      py_object.like_num
    end

    # Whether the text resembles a URL.
    # @return [Boolean]
    def url_like?
      py_object.like_url
    end

    # Whether the text resembles an email address.
    # @return [Boolean]
    def email_like?
      py_object.like_email
    end
  end
end
