# frozen_string_literal: true
module Problem
  module Services
    class BusinessCalendarService < ::Services::BusinessCalendarService
      def fetch_policies
        @_bh_policies ||= Workspace.ws_execution_rules_order(item.workspace.business_calendar_policies.problem)
      end
    end
  end
end
