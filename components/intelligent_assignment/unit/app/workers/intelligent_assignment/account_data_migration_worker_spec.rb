# frozen_string_literal: true

require "#{ROOT}/components/intelligent_assignment/app/workers/intelligent_assignment/account_data_migration_worker"

RSpec.describe IntelligentAssignment::AccountDataMigrationWorker, type: :unit do
  let(:mock_rails_logger) { instance_double('Logger') }
  let(:mock_sidekiq_worker_class) { class_double('SidekiqWorker') }
  let(:mock_agent_migration_worker) { class_double('IntelligentAssignment::AgentDataMigrationWorker') }
  let(:mock_migration_service) { instance_double('IntelligentAssignment::RouteIq::MigrationService') }

  subject { described_class.new }

  before do
    stub_const('SidekiqWorker', mock_sidekiq_worker_class)
    stub_const('Rails', double('Rails', logger: mock_rails_logger))
    stub_const('IntelligentAssignment::AgentDataMigrationWorker', mock_agent_migration_worker)
    stub_const('IntelligentAssignment::RouteIq::MigrationService', class_double('IntelligentAssignment::RouteIq::MigrationService'))

    allow(mock_sidekiq_worker_class).to receive(:enqueue)
    allow(mock_rails_logger).to receive(:error)
    allow(IntelligentAssignment::RouteIq::MigrationService).to receive(:new).and_return(mock_migration_service)
    allow(mock_migration_service).to receive(:migrate_business_calendars)
  end

  describe '#perform' do
    it 'should successfully migrate business calendars and enqueue agent migration' do
      expect(mock_sidekiq_worker_class).to receive(:enqueue).with(mock_agent_migration_worker, anything)

      subject.perform
    end

    it 'should call migrate_business_calendars on MigrationService' do
      expect(mock_migration_service).to receive(:migrate_business_calendars)

      subject.perform
    end

    it 'should handle errors and raise them' do
      error_message = 'Business calendar migration failed'
      allow(mock_migration_service).to receive(:migrate_business_calendars).and_raise(StandardError.new(error_message))

      expect(mock_rails_logger).to receive(:error).with("Business calendar migration failed, e: #{error_message}")

      expect { subject.perform }.to raise_error(StandardError, error_message)
    end

    it 'should not enqueue agent migration if business calendar migration fails' do
      allow(mock_migration_service).to receive(:migrate_business_calendars).and_raise(StandardError.new('Failed'))

      expect(mock_sidekiq_worker_class).not_to receive(:enqueue)

      expect { subject.perform }.to raise_error(StandardError)
    end
  end
end
