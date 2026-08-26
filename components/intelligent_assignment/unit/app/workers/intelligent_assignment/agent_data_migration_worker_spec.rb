# frozen_string_literal: true

require "#{ROOT}/components/intelligent_assignment/app/workers/intelligent_assignment/agent_data_migration_worker"

RSpec.describe IntelligentAssignment::AgentDataMigrationWorker, type: :unit do
  let(:mock_account_instance) { instance_double('Account') }
  let(:mock_agents) { instance_double('Agent') }
  let(:mock_rails_logger) { instance_double('Logger') }
  let(:mock_sidekiq_worker_class) { class_double('SidekiqWorker') }
  let(:mock_account_class) { class_double('Account') }
  let(:mock_ticket_migration_worker) { class_double('IntelligentAssignment::TicketDataMigrationWorker') }
  let(:mock_migration_service) { instance_double('IntelligentAssignment::RouteIq::MigrationService') }

  subject { described_class.new }

  before do
    stub_const('Account', mock_account_class)
    stub_const('SidekiqWorker', mock_sidekiq_worker_class)
    stub_const('Rails', double('Rails', logger: mock_rails_logger))
    stub_const('IntelligentAssignment::TicketDataMigrationWorker', mock_ticket_migration_worker)
    stub_const('IntelligentAssignment::RouteIq::MigrationService', class_double('IntelligentAssignment::RouteIq::MigrationService'))
    stub_const('Sharding', class_double('Sharding'))

    allow(mock_account_class).to receive(:current).and_return(mock_account_instance)
    allow(mock_account_instance).to receive(:agents).and_return(mock_agents)
    allow(mock_agents).to receive(:exec_method_in_batches_async).and_return(true)
    allow(mock_sidekiq_worker_class).to receive(:enqueue)
    allow(mock_rails_logger).to receive(:error)
    allow(IntelligentAssignment::RouteIq::MigrationService).to receive(:new).and_return(mock_migration_service)
    allow(mock_migration_service).to receive(:migrate_agents)
    allow(Sharding).to receive(:run_on_replica).and_yield
  end

  describe '#perform' do
    it 'should successfully migrate agents and enqueue ticket migration' do
      expect(mock_sidekiq_worker_class).to receive(:enqueue).with(mock_ticket_migration_worker, anything)

      subject.perform({})
    end

    it 'should call migrate_agents on MigrationService' do
      expect(mock_migration_service).to receive(:migrate_agents)

      subject.perform({})
    end

    it 'should handle errors and raise them' do
      error_message = 'Agent migration failed'
      allow(mock_migration_service).to receive(:migrate_agents).and_raise(StandardError.new(error_message))

      expect(mock_rails_logger).to receive(:error).with("Agent migration failed, e: #{error_message}")

      expect { subject.perform({}) }.to raise_error(StandardError, error_message)
    end

    it 'should not enqueue ticket migration if agent migration fails' do
      allow(mock_migration_service).to receive(:migrate_agents).and_raise(StandardError.new('Failed'))

      expect(mock_sidekiq_worker_class).not_to receive(:enqueue)

      expect { subject.perform({}) }.to raise_error(StandardError)
    end
  end
end
