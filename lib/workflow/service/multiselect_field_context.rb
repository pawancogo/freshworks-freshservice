# frozen_string_literal: true

module Workflow
  module Service
    class MultiselectFieldContext < IterationContextBase
      def initialize(attrs = {}, f_name)
        @attributes = {}
        attrs = attrs.with_indifferent_access

        attrs.each do |key, val|
          @attributes[key.to_s] = val
        end

        computed_value = attrs['id'] || attrs['value'] || attrs['name']
        @attributes[f_name.to_s] = computed_value

        value = attrs['value'].presence || attrs['name']

        @attributes['value'] = value
      end
    end
  end
end
