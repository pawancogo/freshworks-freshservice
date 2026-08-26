# frozen_string_literal: true
module Problem
  module Field
    class StatusFieldDefaultChoiceProvider
      def choices
        if formserv_writes_only_enabled?
          default_choices
        else
          override_choices
        end
      end

      private

      def default_choices
        choice_redis_key = Redis::RedisKeys.key(:problemfield_display_id, Account.current.id)
        Itil::ProblemConstants::DEFAULT_STATUSES.map.with_index(1) do |status, index|
          result = ::Field::IdGenerator.next_choice_id(::FormService::Field::Constants::CHOICE_ID_TABLE, choice_redis_key)

          ::FormService::FieldChoices::StatusChoiceTemplate.new(
            id: result[:id],
            display_id: result[:display_id],
            value: I18n.t("itil.problem.status.#{status[1]}"),
            position: index,
            deleted: false,
            custom: false,
            api_name: status[1].parameterize(separator: '_'),
            sla_timer: Itil::ProblemConstants::DEFAULT_SLA_TIMER[status[0]]
          )
        end
      end

      def override_choices
        Itil::Status.problem_statuses.map do |choice|
          ::FormService::FieldChoices::StatusChoiceTemplate.new(
            id: choice.id,
            display_id: choice.status_id,
            value: choice.name,
            position: choice.position,
            deleted: choice.deleted,
            custom: !!!choice.is_default,
            api_name: choice.api_name,
            sla_timer: choice.sla_timer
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
