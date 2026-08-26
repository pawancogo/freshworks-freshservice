# frozen_string_literal: true

# Add ActiveSupport extensions for duration methods
class Integer
  def days
    self * 24 * 60 * 60
  end

  def months
    self * 30.days
  end

  def ago
    # Return a simple value for testing, avoiding Time.zone.now complexity
    self
  end
end

require "#{ROOT}/components/intelligent_assignment/lib/intelligent_assignment/route_iq/migration_service"

RSpec.describe IntelligentAssignment::RouteIq::MigrationService, type: :unit do
  let(:account_id) { 123 }
  let(:mock_account) { instance_double('Account') }
  let(:mock_business_calendar) { instance_double('BusinessCalendar') }
  let(:mock_agents) { instance_double('Agent') }
  let(:mock_tickets) { instance_double('Helpdesk::Ticket') }

  subject { described_class.new(mock_account) }

  before do
    stub_const('Account', class_double('Account'))
    stub_const('Sharding', class_double('Sharding'))
    stub_const('Itil::RedisKeys::ROUTE_IQ_MIGRATION_IN_PROGRESS', "route_iq_migration_#{account_id}")

    # Create a proper stub for Helpdesk::Ticket with constants
    ticket_class = Class.new
    ticket_class.const_set(:RESOLVED, 4)
    ticket_class.const_set(:CLOSED, 5)
    stub_const('Helpdesk', Module.new)
    stub_const('Helpdesk::Ticket', ticket_class)

    allow(mock_account).to receive(:id).and_return(account_id)
    allow(mock_account).to receive(:business_calendar).and_return(mock_business_calendar)
    allow(mock_account).to receive(:agents).and_return(mock_agents)
    allow(mock_account).to receive(:tickets).and_return(mock_tickets)

    allow(mock_business_calendar).to receive(:exec_method_in_batches_async)
    allow(mock_agents).to receive(:exec_method_in_batches_async)
    allow(mock_tickets).to receive(:exec_method_in_batches_async)

    allow(Sharding).to receive(:run_on_replica).and_yield
  end

  describe '#migrate_business_calendars' do
    it 'runs on replica and calls exec_method_in_batches_async' do
      expect(Sharding).to receive(:run_on_replica).and_yield
      expect(mock_business_calendar).to receive(:exec_method_in_batches_async).with(nil, {
        exec_method_name: { push_business_calendar_to_route_iq: nil },
        select: 'id,version'
      })

      subject.migrate_business_calendars
    end
  end

  describe '#migrate_agents' do
    it 'runs on replica and calls exec_method_in_batches_async' do
      expect(Sharding).to receive(:run_on_replica).and_yield
      expect(mock_agents).to receive(:exec_method_in_batches_async).with(nil, {
        exec_method_name: { push_agent_to_route_iq: nil }
      })

      subject.migrate_agents
    end
  end

  describe '#migrate_tickets' do
    it 'runs on replica and calls exec_method_in_batches_async with explicit conditions' do
      expect(Sharding).to receive(:run_on_replica).and_yield
      expected_conditions = [
        'helpdesk_tickets.deleted = ? AND helpdesk_tickets.status NOT IN (?, ?) AND helpdesk_tickets.spam = ? AND helpdesk_tickets.updated_at > ?',
        false,
        Helpdesk::Ticket::RESOLVED,
        Helpdesk::Ticket::CLOSED,
        false,
        6.months.ago
      ]
      expect(mock_tickets).to receive(:exec_method_in_batches_async).with(expected_conditions, {
        exec_method_name: { push_ticket_to_route_iq: nil },
        progress_flag: "route_iq_migration_#{account_id}"
      })

      subject.migrate_tickets
    end
  end
end
