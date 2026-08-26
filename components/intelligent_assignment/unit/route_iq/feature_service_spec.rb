# frozen_string_literal: true

require "#{ROOT}/components/intelligent_assignment/lib/intelligent_assignment/route_iq/feature_service"

RSpec.describe IntelligentAssignment::RouteIq::FeatureService, type: :unit do
  let(:account_id) { 123 }
  let(:redis_key) { "route_iq_data_drop_#{account_id}" }
  let(:mock_redis) { instance_double('Redis') }
  let(:mock_account_service_class) { class_double('IntelligentAssignment::Public::AccountService') }

  subject { described_class.new(account_id) }

  before do
    stub_const('Itil::RedisKeys::ROUTE_IQ_DATA_DROP', "route_iq_data_drop_#{account_id}")
    stub_const('Itil::RedisKeys::ROUTE_IQ_MIGRATION_IN_PROGRESS', 'route_iq_migration_%{account_id}')
    stub_const('IntelligentAssignment::Public::PolicyDataManageService', class_double('IntelligentAssignment::Public::PolicyDataManageService'))
    allow(IntelligentAssignment::Public::PolicyDataManageService).to receive(:execute)
    stub_const('Account', Class.new)
    # Create a mock BaseRedis class
    mock_base_redis = double('BaseRedis')
    allow(mock_base_redis).to receive(:sorted_key_exists).and_return(false)
    allow(mock_base_redis).to receive(:remove_others_sorted_key)
    allow(mock_base_redis).to receive(:set_key)
    stub_const('BaseRedis', mock_base_redis)
    stub_const('IntelligentAssignment::Public::AccountService', mock_account_service_class)
    allow(mock_account_service_class).to receive(:execute)

    # Stub missing constants to avoid autoloading in unit tests
    stub_const('IntelligentAssignment::Public::PolicyDataManageService',
               class_double('IntelligentAssignment::Public::PolicyDataManageService'))
    allow(IntelligentAssignment::Public::PolicyDataManageService).to receive(:execute)

    stub_const('Account', Class.new) unless defined?(Account)
    allow(Account).to receive(:current)

    # Stub IntelligentAssignment::Logger
    stub_const('IntelligentAssignment::Logger', class_double('IntelligentAssignment::Logger'))
    allow(IntelligentAssignment::Logger).to receive(:log_error)
  end

  describe '#initialize' do
    it 'sets account_id' do
      expect(subject.account_id).to eq(account_id)
    end
  end

  describe '#sync_to_route_iq_service' do
    context 'when data does not exist' do
      before do
        allow(BaseRedis).to receive(:sorted_key_exists).with(redis_key, account_id).and_return(false)
      end

      it 'checks if data exists in Redis' do
        expect(BaseRedis).to receive(:sorted_key_exists).with(redis_key, account_id)
        subject.sync_to_route_iq_service
      end

      it 'removes others sorted key' do
        expect(BaseRedis).to receive(:remove_others_sorted_key).with(redis_key, account_id)
        subject.sync_to_route_iq_service
      end

      it 'sets migration flag' do
        migration_key = "route_iq_migration_#{account_id}"
        expect(BaseRedis).to receive(:set_key).with(migration_key, true)
        subject.sync_to_route_iq_service
      end

      it 'calls AccountService with migrate_data true' do
        expect(mock_account_service_class).to receive(:execute).with(operation: 'create', migrate_data: true)
        subject.sync_to_route_iq_service
      end

      it 'logs error and re-raises exception when AccountService.execute fails' do
        error = StandardError.new('Route-IQ service error')
        allow(mock_account_service_class).to receive(:execute).and_raise(error)

        expect(IntelligentAssignment::Logger).to receive(:log_error).with(
          exception: error,
          description: 'Route-IQ data sync failed for create account',
          current_account_id: account_id
        )

        expect { subject.sync_to_route_iq_service }.to raise_error(StandardError, 'Route-IQ service error')
      end
    end

    context 'when data exists' do
      before do
        allow(BaseRedis).to receive(:sorted_key_exists).with(redis_key, account_id).and_return(true)
      end

      it 'checks if data exists in Redis' do
        expect(BaseRedis).to receive(:sorted_key_exists).with(redis_key, account_id)
        subject.sync_to_route_iq_service
      end

      it 'removes others sorted key' do
        expect(BaseRedis).to receive(:remove_others_sorted_key).with(redis_key, account_id)
        subject.sync_to_route_iq_service
      end

      it 'does not set migration flag' do
        migration_key = "route_iq_migration_#{account_id}"
        expect(BaseRedis).not_to receive(:set_key).with(migration_key, true)
        subject.sync_to_route_iq_service
      end

      it 'calls AccountService with migrate_data false' do
        expect(mock_account_service_class).to receive(:execute).with(operation: 'create', migrate_data: false)
        subject.sync_to_route_iq_service
      end
    end
  end
end
