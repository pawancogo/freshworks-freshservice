# frozen_string_literal: true

module Itil
  module FormFields
    # Updates field_details hash for formserv payload: default_status choices
    # (merge recreated/soft-deleted), custom_dropdown/nested_field choices (add id/display_id when missing).
    class PayloadIdUpdaterService
      def initialize(field_details:, choice_redis_key:)
        @field_details = field_details
        @choice_redis_key = choice_redis_key
      end

      def update
        return @field_details if @field_details.blank?

        details = @field_details.dup
        details[:virtual_id] = generate_field_id if details[:id].blank?
        details[:levels].each { |level| level['virtual_id'] = generate_field_id if level['id'].blank? } if details[:levels].present?
        field_type = details[:field_type].to_sym
        add_choice_ids!(details) if field_type == :custom_dropdown || field_type == :nested_field
        details
      end

      private

      def add_choice_ids!(field_details)
        choices = field_details[:choices]
        return if choices.blank?

        modified_choices = add_choice_ids_to_level(Array(choices))
        field_details[:choices] = modified_choices
        field_details[:picklist_values_attributes] = modified_choices if field_details[:picklist_values_attributes].present?
      end

      def add_choice_ids_to_level(choices)
        return [] if choices.blank?

        choices.map do |choice|
          enriched = choice.dup
          if choice_id_missing?(enriched)
            result = ::Field::IdGenerator.next_choice_id(::FormService::Field::Constants::CHOICE_ID_TABLE, @choice_redis_key)
            enriched['virtual_id'] = result[:id]
            enriched['display_id'] = result[:display_id]
          end
          nested = enriched['nested_options']
          enriched['nested_options'] = add_choice_ids_to_level(Array(nested)) if nested.present?
          enriched
        end
      end

      def choice_id_missing?(choice)
        id = choice['id']
        id.blank? || id.to_i == 0
      end

      def generate_field_id
        ::Field::IdGenerator.next_field_id(::FormService::Field::Constants::FIELD_ID_TABLE)
      end
    end
  end
end
