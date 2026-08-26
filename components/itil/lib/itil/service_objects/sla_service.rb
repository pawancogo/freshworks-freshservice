# frozen_string_literal: true
module Itil
  module ServiceObjects
    class SlaService < ::ServiceObjects::ApplicationService
      attr_reader :item

      def initialize(entity)
        @item = entity
      end

      def fetch_sla_policies
        Workspace.ws_execution_rules_order(mod_sla_policies.non_default.active)
      end

      def set_sla_policy(new_policy)
        item.sla_policy = new_policy
      end

      def set_default_sla_policy
        item.sla_policy = default_sla_policy
      end

      def sla_timer_off?(status_id)
        sla_timer_from_cache[:off].include?(status_id)
      end

      def resolved?
        item.status.in?(resolved_statuses)
      end

      def resolved_statuses
        raise NotImplementedError
      end

      def sla_timer_on?(status_id)
        sla_timer_from_cache[:on].include?(status_id)
      end

      def sla_timer_from_cache
        raise NotImplementedError
      end

      def compute_sla_policy?
        sla_enabled_for_self? && (item.new_record? || condition_fields_changed? || item.sla_policy.nil? || item.sla_policy.deleted?)
      end

      def condition_fields_changed?
        raise NotImplementedError
      end

      def update_due_by?
        sla_enabled_for_self? && !item.manual_dueby? && conditions_for_dueby
      end

      def conditions_for_dueby
        (item.new_record? || condition_fields_changed? ||
          item.sla_policy_id_changed? || item.priority_changed?) || (
          item.status_changed? && (status_off_to_on? || stopped_state_to_closed_or_resolved?)
        )
      end

      def status_off_to_on?
        sla_timer_on?(item.status) && !item_state.sla_timer_stopped_at.nil?
      end

      def stopped_state_to_closed_or_resolved?
        resolved? && previous_was_sla_stop_state?
      end

      def previous_was_sla_stop_state?
        sla_timer_off?(item.status_was)
      end

      def base_condition
        false
      end

      def update_due_by
        item.due_by = calculate_due_by
      end

      def calculate_due_by
        created_time = item.created_at || Time.zone.now
        total_time_worked = item_state.resolution_time_by_bhrs.to_i # 0 if nil
        calendar = item.business_calendar || Group.default_business_calendar(item.group)
        sla_detail.calculate_due_by(created_time, total_time_worked, calendar)
      end

      def sla_detail
        item.sla_policy.sla_details.find_by(priority: item.priority)
      end

      def business_hrs_calculation(from_time, to_time, business_calendar)
        Time.zone.parse(from_time.to_s).business_time_until(Time.zone.parse(to_time.to_s), business_calendar)
      end

      def update_resolution_time?
        sla_enabled_for_self? && ((item.new_record? || condition_fields_changed? ||
          item.sla_policy_id_changed? || item.priority_changed?) ||
          (item.status_changed? && !off_to_off_state?))
      end

      def off_to_off_state?
        !status_off_to_on? && previous_was_sla_stop_state?
      end

      def update_resolution_time_by_bhrs
        item_state.resolution_time_updated_at = Time.zone.now
        return if item.new_record? || !item_state.sla_timer_stopped_at.nil?
        Rails.logger.info "Sla service updated resolution_time_by_bhrs:: #{item_state.resolution_time_by_bhrs.to_i + calculate_resolution_time_by_bhrs}, account: #{Account.current.id}" rescue false if Account.current.csk_l2_logs?
        item_state.resolution_time_by_bhrs = item_state.resolution_time_by_bhrs.to_i + calculate_resolution_time_by_bhrs
      end

      def calculate_resolution_time_by_bhrs
        from, to = get_from_and_to_time
        sla_detail = _previous_sla_policy.sla_details.find_by(priority: _previous_priority)
        calendar_service.group = _previous_group
        if sla_detail.override_bhrs
          timein_secs = (to - from).round
        else
          calendar_service.execute do
            timein_secs = business_hrs_calculation(from, to, _previous_business_calendar)
          end
        end
        Rails.logger.info "Sla service set resolution_time_by_bhrs:: #{timein_secs}, account: #{Account.current.id}" rescue false if Account.current.csk_l2_logs?
        timein_secs
      end

      def _previous_priority
        (item.priority_changed? && item.priority_was) ? item.priority_was : item.priority
      end

      def _previous_group
        (item.group_id_changed? && item.group_id_was) ? current_account.groups_from_cache.detect { |g| item.group_id_was == g.id } : item.group
      end

      def _previous_business_calendar
        calendar_id = item.business_calendar_id_changed? ? item.business_calendar_id_was : item.business_calendar_id
        calendar_id ? (current_account.all_business_calendars.find_by(id: calendar_id) || item.business_calendar) : item.business_calendar
      end

      def _previous_sla_policy
        policy_id = item.sla_policy_id_changed? ? (item.sla_policy_id_was.presence || item.sla_policy_id) : item.sla_policy_id
        policy_id ? (mod_sla_policies.find_by(id: policy_id).presence || default_sla_policy) : default_sla_policy
      end

      def mod_sla_policies
        raise NotImplementedError
      end

      def get_from_and_to_time
        [(item_state.resolution_time_updated_at_was.presence || item.created_at.presence || Time.zone.now), item_state.resolution_time_updated_at]
      end

      def default_sla_policy
        raise NotImplementedError
      end

      def current_account
        @current_account ||= Account.current
      end

      def sla_enabled_for_self?
        false
      end

      def calendar_service
        raise NotImplementedError
      end

      def item_state
        raise NotImplementedError
      end
    end
  end
end
