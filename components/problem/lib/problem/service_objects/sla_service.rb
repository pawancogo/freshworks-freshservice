# frozen_string_literal: true
module Problem
  module ServiceObjects
    class SlaService < Itil::ServiceObjects::SlaService
      DEFAULT_FIELDS_FOR_SLA_CHANGES = %i[owner_id group_id impact subject department_id category sub_category item_category].freeze

      def condition_fields_changed?
        default_fields_changed? || custom_fields_changed?
      end

      def default_fields_changed?
        # any fields except these fields changed - default_status default_priority default_requester default_planned_start_date default_planned_end_date default_planned_effort
        DEFAULT_FIELDS_FOR_SLA_CHANGES.any? do |field|
          return true if item.changes.key?(field)
        end
        false
      end

      def custom_fields_changed?
        if item.custom_field
          # if any field present other than date fields return true.
          return true if item.custom_field.changes.keys.any? { |change| !Itil::ProblemField::DATE_FIELDS.include?(change) }
        end

        if item.additional_data # for global fields changed.
          return true if item.additional_data.changes.keys.any? { |change| !Itil::ProblemField::GLOBAL_FIELD_COLUMNS[:custom_date].include?(change) }
        end
        false
      end

      def sla_enabled_for_self?
        base_condition && (item.new_record? || !item.manual_dueby)
      end

      def sla_timer_from_cache
        @_sla_timer_from_cache ||= current_account.problem_status_id_by_sla_timer_from_cache
      end

      def mod_sla_policies
        item.workspace.sla_policies.problem
      end

      def resolved_statuses
        Itil::ProblemConstants::RESOLVED_STATUSES
      end

      def default_sla_policy
        @_default_sla_policy ||= item.workspace.sla_policies.problem_default
      end

      def base_condition
        @_base_condition ||= current_account.problem_sla_policy_enabled?
      end

      def calendar_service
        @_calendar_service ||= Problem::Services::BusinessCalendarService.new(item, item.group)
      end

      def item_state
        @_item_state ||= (item.problem_state.presence || item.build_problem_state)
      end
    end
  end
end
