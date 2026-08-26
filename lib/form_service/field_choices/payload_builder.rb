# frozen_string_literal: true
module FormService
  module FieldChoices
    class PayloadBuilder
      def initialize(choice_list: [])
        @choice_list = choice_list
      end

      def build
        @choice_list.map do |choice|
          {}.tap do |choice_hash|
            choice_hash[:id] = choice.id.to_s if choice.id
            choice_hash[:position] = choice.position
            choice_hash[:value] = choice.value
            choice_hash[:custom] = choice.custom
            choice_hash[:internal_name] = choice.api_name if choice.api_name
            choice_hash[:choice_options] = choice.choice_options
            choice_hash[:dependent_ids] = choice.dependent_ids if choice.dependent_ids
            choice_hash[:_destroy] = true if choice.try(:destroy)
          end
        end
      end
    end
  end
end
