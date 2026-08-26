# frozen_string_literal: true

module Problem
  module Field
    class PriorityFieldDefaultChoiceProvider
      def initialize(overriden_field:)
        @overriden_field = overriden_field
      end

      def choices
        if formserv_writes_only_enabled?
          default_choices
        else
          override_choices
        end
      end

      private

      def default_choices
        Itil::ProblemConstants::PRIORITY_KEYS_BY_NAME.map.with_index(1) do |priority, index|
          ::FormService::FieldChoices::Template.new(
            id: priority[1],
            value: priority[0],
            position: index,
            deleted: false,
            custom: false,
            api_name: priority[0].parameterize(separator: '_')
          )
        end
      end

      def override_choices
        return [] if @overriden_field&.choices.blank?

        @overriden_field.choices.map.with_index(1) do |choice, index|
          ::FormService::FieldChoices::Template.new(
            id: choice[1],
            value: choice[0],
            position: index + 1,
            deleted: false,
            custom: false,
            api_name: choice[0].parameterize(separator: '_'),
          )
        end
      end

      def formserv_writes_only_enabled?
        config = Account.current.formserv_module_configuration_from_cache('Itil::ProblemField')
        config&.write_mode_formserv_only? || false
      end
    end
  end
end
