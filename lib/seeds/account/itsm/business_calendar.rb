# frozen_string_literal: true
module Seeds
  module Account
    module Itsm
      class BusinessCalendar < Seeds::BaseFixture
        def seed
          return if current_account.cloned_account?
          seed_business_calendar
        end

        private

        def seed_business_calendar
          current_user_id = User.current&.id
          calendar_name = 'Default'
          workspace_id = current_account.multi_ws_source_account ? ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID : ::Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
          business_calendar = ::BusinessCalendar.new(
            business_time_data: ::BusinessCalendar::DEFAULT_SEED_DATA,
            holiday_data: ::BusinessCalendar::HOLIDAYS_SEED_DATA,
            time_zone: current_account.time_zone,
            is_default: true,
            name: calendar_name,
            description: 'Default Business Calendar',
            api_name: ::BusinessCalendar.api_name_formator(calendar_name),
            position: 1,
            version: 2,
            workspace_id: workspace_id
          )
          business_calendar.account_id = current_account.id
          business_calendar.created_by = current_user_id
          business_calendar.updated_by = current_user_id

          ::BusinessCalendar.import!([business_calendar], validate: false, on_duplicate_key_update: [:name])
        end
      end
    end
  end
end
