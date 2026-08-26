# frozen_string_literal: true

module IntelligentAssignment
  module RouteIq
    class MigrationService
      attr_reader :account

      def initialize(account = nil)
        @account = account || Account.current
      end

      def migrate_business_calendars
        Sharding.run_on_replica do
          account.business_calendar.exec_method_in_batches_async(nil, {
            exec_method_name: { push_business_calendar_to_route_iq: nil },
            select: 'id,version'
          })
        end
      end

      def migrate_agents
        Sharding.run_on_replica do
          account.agents.exec_method_in_batches_async(nil, {
            exec_method_name: { push_agent_to_route_iq: nil }
          })
        end
      end

      def migrate_tickets
        Sharding.run_on_replica do
          conditions = [
            "helpdesk_tickets.deleted = ? AND helpdesk_tickets.status NOT IN (?, ?) AND helpdesk_tickets.spam = ? AND helpdesk_tickets.updated_at > ?",
            false, Helpdesk::Ticket::RESOLVED, Helpdesk::Ticket::CLOSED, false, 6.months.ago
          ]

          account.tickets.exec_method_in_batches_async(conditions, {
            exec_method_name: { push_ticket_to_route_iq: nil },
            progress_flag: Itil::RedisKeys::ROUTE_IQ_MIGRATION_IN_PROGRESS % { account_id: account.id }
          })
        end
      end
    end
  end
end
