# frozen_string_literal: true

require 'spec_helper'

RSpec.describe IntelligentAssignment::RouteIq::MigrationService, type: :service do

  before do
    @service = described_class.new(@account)
    allow_any_instance_of(BusinessCalendar).to receive(:push_to_central_v2)
    allow_any_instance_of(Agent).to receive(:push_to_central_v2)
    allow_any_instance_of(Helpdesk::Ticket).to receive(:push_to_central_v2)
  end

  describe '#migrate_business_calendars', :sidekiq_testing_inline do
    it 'executes migration successfully and calls push method on business calendar' do
      call_count = 0
      allow_any_instance_of(BusinessCalendar).to receive(:push_business_calendar_to_route_iq) do
        call_count += 1
      end

      expect { @service.migrate_business_calendars }.not_to raise_error
      expect(call_count).to eq(@account.business_calendar.count)
    end
  end

  describe '#migrate_agents', :sidekiq_testing_inline do
    it 'executes migration successfully and calls push method on agents' do
      agents_count = @account.agents.count
      call_count = 0
      allow_any_instance_of(Agent).to receive(:push_agent_to_route_iq) do
        call_count += 1
      end

      expect { @service.migrate_agents }.not_to raise_error
      expect(call_count).to eq(agents_count)
    end

    it 'processes all agents without errors' do
      expect { @service.migrate_agents }.not_to raise_error
    end
  end

  describe '#migrate_tickets', :sidekiq_testing_inline do
    it 'executes migration successfully and calls push method on eligible tickets' do
      eligible_tickets = @account.tickets
                                .where(deleted: false, spam: false)
                                .where.not(status: [Helpdesk::Ticket::RESOLVED, Helpdesk::Ticket::CLOSED])
                                .where('updated_at > ?', 6.months.ago)
      eligible_count = eligible_tickets.count

      call_count = 0
      allow_any_instance_of(Helpdesk::Ticket).to receive(:push_ticket_to_route_iq) do
        call_count += 1
      end

      expect { @service.migrate_tickets }.not_to raise_error
      expect(call_count).to eq(eligible_count)
    end
  end
end
