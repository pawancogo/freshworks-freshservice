# frozen_string_literal: true
module Change
  module Services
    class BusinessCalendarService < ::Services::BusinessCalendarService
      def fetch_policies
        @bh_policies ||= Workspace.ws_execution_rules_order(item.workspace.business_calendar_policies.change)
      end
    end
  end
end
