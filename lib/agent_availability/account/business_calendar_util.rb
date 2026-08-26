# frozen_string_literal: true
module AgentAvailability
  module Account
    class BusinessCalendarUtil
      class << self
        # Groups business calendar IDs by account ID from a list of values.
        # Example input:
        #   ["123:101:1", "124:102:2", "123:103:1"]
        # Example output:
        #   { "123" => ["101", "103"], "124" => ["102"] }
        def group_by_account_id(account_calendar_ids)
          business_calendars_by_account = Hash.new { |hash, key| hash[key] = [] }

          account_calendar_ids.each do |entry|
            account_id, business_calendar_id, _day = entry.split(":", 3)
            business_calendars_by_account[account_id.to_i] << business_calendar_id.to_i
          end
          business_calendars_by_account
        end
      end
    end
  end
end
