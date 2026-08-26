# frozen_string_literal: true

module FormService
  module FieldChoices
    class TemplateBuilder
      def initialize(choice_config_list:, choices_override:)
        @choice_config_list = Array(choice_config_list)
        @choices_override = Array(choices_override)
        @choices_override_by_id = @choices_override.index_by(&:id)
      end

      def build
        @choice_config_list.map do |choice|
          enriched_choice = choice.dup.symbolize_keys
          choice_config_hash = build_choice_template(choice: enriched_choice)
          choice_template(choice_config_hash)
        end
      end

      private

      def build_choice_template(choice:)
        {}.tap do |choice_config|
          choice_config[:id] = choice_id(choice)
          choice_config[:value] = choice[:value]
          choice_config[:display_id] = choice[:display_id]
          choice_config[:position] = choice[:position] || overridden_choice_value(choice, :position)
          choice_config[:destroy] = choice[:_destroy] == 1
          choice_config[:custom] = !(choice[:is_default] || false)
          choice_config[:dependent_ids] = choice[:dependent_ids] if choice[:dependent_ids]
          choice_config[:parent_id] = choice[:parent_id]
          choice_config[:parent_type] = choice[:parent_type]
          choice_config[:api_name] = choice[:api_name] || overridden_choice_value(choice, :api_name)
        end
      end

      def choice_id(choice)
        choice[:virtual_id] || choice[:id]
      end

      def overridden_choice_value(choice, property)
        choice = @choices_override_by_id[choice_id(choice).to_s]
        choice.send(property) if choice && choice.respond_to?(property)
      end

      def choice_template(choice_config_hash)
        ::FormService::FieldChoices::Template.new(**choice_config_hash)
      end
    end
  end
end
