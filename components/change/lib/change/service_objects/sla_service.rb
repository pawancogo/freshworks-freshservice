# frozen_string_literal: true
module Change
  module ServiceObjects
    class SlaService < Itil::ServiceObjects::SlaService
      DEFAULT_FIELDS_FOR_SLA_CHANGES = %i[owner_id group_id impact risk change_type subject department_id category sub_category item_category].freeze

      def condition_fields_changed?
        default_fields_changed? || custom_fields_changed?
      end

      def default_fields_changed?
        # any fields except these fields changed - default_status default_priority default_requester default_planned_start_date default_planned_end_date default_planned_effort default_change_window
        DEFAULT_FIELDS_FOR_SLA_CHANGES.any? do |field|
          return true if item.changes.key?(field)
        end
        false
      end

      def custom_fields_changed?
        if item.custom_field
          # if any field present other than date fields return true.
          return true if item.custom_field.changes.keys.any? { |change| !Itil::ChangeField::DATE_FIELDS.include?(change) }
        end

        if item.additional_data # for global fields changed.
          return true if item.additional_data.changes.keys.any? { |change| !Itil::ChangeField::GLOBAL_FIELD_COLUMNS[:custom_date].include?(change) }
        end
        false
      end

      def sla_enabled_for_self?
        base_condition && (item.new_record? || item.due_by.present?)
      end

      def sla_timer_from_cache
        @sla_timer_from_cache ||= current_account.change_status_id_by_sla_timer_from_cache
      end

      def mod_sla_policies
        item.workspace.sla_policies.change
      end

      def resolved_statuses
        Itil::ChangeConstants::RESOLVED_STATUSES
      end

      def default_sla_policy
        item.workspace.sla_policies.change_default
      end

      def base_condition
        @base_condition ||= current_account.change_sla_policy_enabled?
      end

      def calendar_service
        @calendar_service ||= Change::Services::BusinessCalendarService.new(item, item.group)
      end

      def item_state
        @item_state ||= (item.change_state.presence || item.build_change_state)
      end
    end
  end
end
