# frozen_string_literal: true
module Seeds
  module Account
    module Msp
      class HelpdeskTicketSources < Seeds::BaseFixture
        include Seeds::Helper::HelpdeskTicketSources
        include TicketConstants

        def seed
          msp_source_exclude_list = [:yammer, :feedback_widget, :aws_cloudwatch, :pagerduty, :chatbot, :workplace, :onboarding, :alerts, :offboarding, :journey]
          msp_source_list = TicketConstants::SOURCE_LIST_AFTER_EXCLUSION.reject { |s| msp_source_exclude_list.include?(s[0]) }
          seed_helpdesk_ticket_sources(msp_source_list)
        end
      end
    end
  end
end
