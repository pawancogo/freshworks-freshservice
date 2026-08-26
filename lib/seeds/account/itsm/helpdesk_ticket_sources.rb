# frozen_string_literal: true
module Seeds
  module Account
    module Itsm
      class HelpdeskTicketSources < Seeds::BaseFixture
        include Seeds::Helper::HelpdeskTicketSources
        include TicketConstants
        def seed
          source_list = TicketConstants::SOURCE_LIST_AFTER_EXCLUSION
          if current_account.esm_cloud_type?
            source_exclude_list = [:aws_cloudwatch, :pagerduty, :onboarding, :alerts, :offboarding]
            source_list = source_list.reject { |s| source_exclude_list.include?(s[0]) }
          end
          seed_helpdesk_ticket_sources(source_list)
        end
      end
    end
  end
end
