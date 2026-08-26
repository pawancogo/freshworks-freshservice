# frozen_string_literal: true

module Workflow
  module Service
    class ParserContext < IterationContextBase
      def initialize(attrs = {}, key)
        attrs = attrs.with_indifferent_access

        data_value = attrs.key?('value') ? attrs['value'] : attrs
        should_serialize = data_value.is_a?(Hash) || data_value.is_a?(Array)

        @attributes = { 'data' => should_serialize ? data_value.to_json : data_value }
        @key = key
      end
    end
  end
end
