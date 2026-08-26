# frozen_string_literal: true
module Services
  class BusinessCalendarService
    # this class is a base class for all business calendar services. Do not change the common methods here. Override the necessary methods
    attr_accessor :item, :group

    def initialize(item, group)
      @item = item
      @group = group
    end

    def execute
      time_zone = Time.zone
      set_matching_time_zone
      yield
    rescue => e
      Rails.logger.tagged("BUSINESS_CALENDAR_SERVICE") { Rails.logger.error("Error in BusinessCalendarService: #{e.message} \n #{e.backtrace.join("\n")}") }
      NewRelic::Agent.notice_error(e)
    ensure
      Thread.current[TicketConstants::BUSINESS_HOUR_CALLER_THREAD] = nil
      Time.zone = time_zone
    end

    def set_matching_time_zone
      Thread.current[TicketConstants::BUSINESS_HOUR_CALLER_THREAD] = group
      return set_account_time_zone unless current_account.features_included?(:multiple_business_hours)
      if sla_in_bh?
        set_matching_calendar_time_zone
      else
        set_calendar_time_zone
      end
    end

    def sla_in_bh?
      return false unless item.sla_policy
      !item.sla_policy.sla_details.find_by(priority: item.priority).override_bhrs
    end

    def set_matching_calendar_time_zone
      calendar = matching_calendar_by_policies
      Time.zone = calendar.time_zone.presence || set_account_time_zone
      item.business_calendar_id = calendar.id
    end

    def matching_calendar_by_policies
      fetch_policies.each do |policy|
        condition_data = policy.condition_data.deep_symbolize_keys
        return policy.business_calendar if condition_data.blank? # as we're not mandating conditions, we have to support this.
        type_of_condition = condition_data.keys.first
        return policy.business_calendar if RuleEngine::NestedCondition.new(item, type_of_condition.to_sym).process_block(condition_data[type_of_condition])
      end
      item.workspace.business_calendar.default.first
    end

    def fetch_policies
      raise NotImplementedError
    end

    def set_calendar_time_zone
      group&.business_calendar ? set_group_calendar_time_zone : set_account_time_zone
    end

    def set_group_calendar_time_zone
      Time.zone = group.business_calendar.time_zone.presence || set_account_time_zone
    end

    def set_account_time_zone
      Time.zone = current_account.time_zone
    end

    def current_account
      @current_account ||= Account.current
    end
  end
end
