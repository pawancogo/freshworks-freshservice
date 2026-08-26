# frozen_string_literal: true

module ItilBusinessRuleCore
  module Concerns
    module EntityTransformerConcern
      extend ActiveSupport::Concern

      def as_json
        attributes
      end

      private

      def extractable_fields
        raise NoMethodError, "Subclass must define #extractable_fields"
      end

      def current_entity
        raise NoMethodError, "Subclass must define #current_entity"
      end

      def attributes
        result = {}
        extractable_fields.each do |field|
          extract_field_value(field, result)
        end
        result
      end

      def extract_field_value(field, result)
        return nil unless current_entity
        if respond_to?(field, true)
          result[field.to_s] = safe_send(field)
        else
          result[field.to_s] = current_entity.try(field)
        end
      end
    end
  end
end
