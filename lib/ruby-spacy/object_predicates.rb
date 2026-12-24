# frozen_string_literal: true

module Spacy
  # Boolean annotation and structure checks for {Doc} and {Token}. Each
  # predicate delegates to the matching spaCy `has_*` attribute or method.
  # The original Python names remain available through `method_missing`.
  module ObjectPredicates
    # Predicates for {Doc}, reading annotations from `@py_doc`.
    module ForDoc
      # Whether the document has the given token annotation.
      # @param attr [String, Integer] attribute name or id, such as `"DEP"`
      # @param require_complete [Boolean] whether every token must carry the annotation
      # @return [Boolean]
      def annotation?(attr, require_complete: false)
        @py_doc.has_annotation(attr, require_complete: require_complete)
      end
    end

    # Predicates for {Token}, reading flags from `@py_token`.
    module ForToken
      # Whether the token has a syntactic head assigned in the dependency tree.
      # @return [Boolean]
      def head?
        @py_token.has_head
      end

      # Whether morphological annotation is set on the token.
      # @return [Boolean]
      def morph?
        @py_token.has_morph
      end
    end
  end
end
