# frozen_string_literal: true

module FormService
  module FieldChoices
    class StatusChoicesTemplateBuilder < FormService::FieldChoices::TemplateBuilder
      private

      def build_choice_template(choice:)
        super.tap do |choice_config|
          choice_config[:value] = choice[:name]
          choice_config[:display_id] = choice[:status_id]
          choice_config[:sla_timer] = choice[:sla_timer]
        end
      end

      def choice_template(choice_config_hash)
        ::FormService::FieldChoices::StatusChoiceTemplate.new(**choice_config_hash)
      end
    end
  end
end
