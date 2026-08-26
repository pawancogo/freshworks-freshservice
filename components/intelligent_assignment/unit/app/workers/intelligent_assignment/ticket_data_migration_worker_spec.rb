# frozen_string_literal: true

require "#{ROOT}/components/intelligent_assignment/app/workers/intelligent_assignment/ticket_data_migration_worker"

RSpec.describe IntelligentAssignment::TicketDataMigrationWorker, type: :unit do
  let(:mock_account_instance) { instance_double('Account') }
  let(:mock_tickets_scope) { instance_double('Helpdesk::Ticket') }
  let(:mock_rails_logger) { instance_double('Logger') }
  let(:mock_account_class) { class_double('Account') }
  let(:mock_migration_service) { instance_double('IntelligentAssignment::RouteIq::MigrationService') }

  subject { described_class.new }

  before do
    stub_const('Account', mock_account_class)
    stub_const('Rails', double('Rails', logger: mock_rails_logger))
    stub_const('IntelligentAssignment::RouteIq::MigrationService', class_double('IntelligentAssignment::RouteIq::MigrationService'))
    stub_const('Sharding', class_double('Sharding'))

    allow(mock_account_class).to receive(:current).and_return(mock_account_instance)
    allow(mock_account_instance).to receive(:tickets).and_return(mock_tickets_scope)
    allow(mock_tickets_scope).to receive(:unresolved).and_return(mock_tickets_scope)
    allow(mock_tickets_scope).to receive(:active).and_return(mock_tickets_scope)
    allow(mock_tickets_scope).to receive(:updated_in).and_return(mock_tickets_scope)
    allow(mock_tickets_scope).to receive(:exec_method_in_batches_async).and_return(true)
    allow(mock_rails_logger).to receive(:info)
    allow(mock_rails_logger).to receive(:error)
    allow(IntelligentAssignment::RouteIq::MigrationService).to receive(:new).and_return(mock_migration_service)
    allow(mock_migration_service).to receive(:migrate_tickets)
    allow(Sharding).to receive(:run_on_replica).and_yield
  end

  describe '#perform' do
    it 'should successfully migrate ticket data' do
      expect(mock_rails_logger).to receive(:info).with('Ticket migration initiated')
      subject.perform({})
    end

    it 'should call migrate_tickets on MigrationService' do
      expect(mock_migration_service).to receive(:migrate_tickets)
      subject.perform({})
    end

    it 'should handle errors and raise them' do
      error_message = 'Ticket migration failed'
      allow(mock_migration_service).to receive(:migrate_tickets).and_raise(StandardError.new(error_message))

      expect(mock_rails_logger).to receive(:error).with("Ticket migration failed, error: #{error_message}")

      expect { subject.perform({}) }.to raise_error(StandardError, error_message)
    end
  end
end
