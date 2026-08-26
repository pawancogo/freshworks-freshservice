# frozen_string_literal: true
module Utils
  module Utf8
    module ValidateAttributes
      # not restricting only for model, can be also used in any validation class.
      extend ActiveSupport::Concern

      included do
        class_attribute :utf8_attrs
      end

      module ClassMethods
        def validate_utf8_attrs(attrs:, on: [:create, :update])
          self.utf8_attrs = attrs
          validate :utf8_invalid_sequences, on: on
        end
      end

      def utf8_invalid_sequences
        utf8_attrs.each do |attribute|
          return if errors.any?
          utf8_seq_obj = Utils::Utf8::SequenceValidation.new(description: safe_send(attribute[:name]))
          errors.add(:base, :invalid_utf8_sequence, field_name: attribute[:field]) unless utf8_seq_obj.validate?
        end
      end
    end
  end
end
