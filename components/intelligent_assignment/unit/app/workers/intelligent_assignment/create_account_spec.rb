# frozen_string_literal: true

require "#{ROOT}/components/intelligent_assignment/app/workers/intelligent_assignment/create_account.rb"

RSpec.describe IntelligentAssignment::CreateAccount, type: :unit do
  let(:account) { double('Account') }
  let(:business_calendar) { double('BusinessCalendar') }
  let(:migrate_data) { false }
  let(:mock_logger) { class_double('IntelligentAssignment::Logger') }
  let(:mock_sidekiq_worker) { class_double('SidekiqWorker') }
  let(:mock_account_service) { class_double('IntelligentAssignment::RouteIq::AccountService') }
  let(:mock_app_config) { { 'app_name' => 'freshservice' } }

  before do
    # Mock Account.current
    stub_const('Account', double('Account'))
    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:id).and_return(123)
    allow(account).to receive(:full_domain).and_return('test.freshservice.com')
    allow(account).to receive(:business_calendar).and_return(business_calendar)

    # Mock IntelligentAssignment::Logger
    stub_const('IntelligentAssignment::Logger', mock_logger)
    allow(mock_logger).to receive(:log_error)

    # Mock SidekiqWorker
    stub_const('SidekiqWorker', mock_sidekiq_worker)
    allow(mock_sidekiq_worker).to receive(:enqueue)

    # Mock AppConfig
    stub_const('AppConfig', mock_app_config)

    # Mock other dependencies
    stub_const('IntelligentAssignment::AccountDataMigrationWorker', double('AccountDataMigrationWorker'))
    stub_const('IntelligentAssignment::RouteIq::AccountService', mock_account_service)
    allow(mock_account_service).to receive(:call)

  end

  describe '#perform' do
    subject { described_class.new }

    context 'when migrate_data is true' do
      let(:migrate_data) { { migrate_data: true, options: { user_id: 456 } } }
      let(:expected_payload) do
        {
          product_id: 'freshservice',
          account_id: 123,
          domain_name: 'test.freshservice.com'
        }
      end

      it 'enqueues migration worker and calls AccountService with payload and options' do
        expect(mock_sidekiq_worker).to receive(:enqueue).with(IntelligentAssignment::AccountDataMigrationWorker, {})
        expect(mock_account_service).to receive(:call).with(
          operation: 'create',
          payload: expected_payload,
          options: { user_id: 456 }
        )

        subject.perform(migrate_data)
      end
    end

    context 'when migrate_data is false' do
      let(:migrate_data) { { migrate_data: false, options: { user_id: 456 } } }
      let(:expected_payload) do
        {
          product_id: 'freshservice',
          account_id: 123,
          domain_name: 'test.freshservice.com'
        }
      end

      it 'does not enqueue migration worker but calls AccountService with payload and options' do
        expect(mock_sidekiq_worker).not_to receive(:enqueue)
        expect(mock_account_service).to receive(:call).with(
          operation: 'create',
          payload: expected_payload,
          options: { user_id: 456 }
        )

        subject.perform(migrate_data)
      end
    end

    context 'when service raises an error' do
      let(:migrate_data) { { migrate_data: false, options: { user_id: 456 } } }
      let(:error) { StandardError.new('API connection failed') }

      before do
        allow(IntelligentAssignment::RouteIq::AccountService).to receive(:call).and_raise(error)
      end

      it 'logs the error and re-raises it' do
        expect(mock_logger).to receive(:log_error).with(exception: error, current_account_id: 123)
        expect { subject.perform(migrate_data) }.to raise_error(StandardError, 'API connection failed')
      end
    end

    context 'when options is nil' do
      let(:migrate_data) { { migrate_data: false, options: nil } }

      it 'calls AccountService with nil options' do
        expect(mock_account_service).to receive(:call).with(
          operation: 'create',
          payload: {
            product_id: 'freshservice',
            account_id: 123,
            domain_name: 'test.freshservice.com'
          },
          options: nil
        )

        subject.perform(migrate_data)
      end
    end

    context 'when options is empty hash' do
      let(:migrate_data) { { migrate_data: false, options: {} } }

      it 'calls AccountService with empty options' do
        expect(mock_account_service).to receive(:call).with(
          operation: 'create',
          payload: {
            product_id: 'freshservice',
            account_id: 123,
            domain_name: 'test.freshservice.com'
          },
          options: {}
        )

        subject.perform(migrate_data)
      end
    end

    context 'when testing private methods' do
      it 'should enqueue migration worker' do
        expect(SidekiqWorker).to receive(:enqueue).with(IntelligentAssignment::AccountDataMigrationWorker, {})
        subject.send(:enqueue_migration_worker)
      end

      it 'should return correct account create payload' do
        expected_payload = {
          product_id: 'freshservice',
          account_id: 123,
          domain_name: 'test.freshservice.com'
        }
        expect(subject.send(:account_create_payload)).to eq(expected_payload)
      end

      it 'should return current account' do
        expect(subject.send(:account)).to eq(account)
      end
    end
  end
end
