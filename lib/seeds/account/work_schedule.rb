# frozen_string_literal: true
module Seeds
  module Account
    class WorkSchedule < Seeds::BaseFixture
      def seed
        return if current_account.cloned_account?
        ::WorkSchedule.seed(:account_id) do |s|
          s.account_id = current_account.id
          s.is_default = true
          s.name = 'Default'
          s.description = 'Default Work Schedule'
          s.business_calendar_id = current_account.default_business_calendar.id
        end
      end
    end
  end
end
