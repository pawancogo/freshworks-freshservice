# frozen_string_literal: true

require "#{ROOT}/components/intelligent_assignment/lib/intelligent_assignment/public/account_service"

RSpec.describe IntelligentAssignment::Public::AccountService, type: :unit do
  let(:mock_create_account_class) { class_double('IntelligentAssignment::CreateAccount') }
  let(:mock_manage_account_class) { class_double('IntelligentAssignment::ManageAccount') }
  let(:mock_sidekiq_worker_class) { class_double('SidekiqWorker') }
  let(:mock_global_sidekiq_worker_class) { class_double('GlobalSidekiqWorker') }
  let(:mock_account) { double('Account', id: 123, full_domain: 'test.freshservice.com') }
  let(:mock_user) { double('User', id: 456) }
  let(:mock_account_managers) { double('account_managers', last: mock_user) }
  let(:mock_privileges) { class_double('IntelligentAssignment::Privileges') }

  before do
    stub_const('IntelligentAssignment::CreateAccount', mock_create_account_class)
    stub_const('IntelligentAssignment::ManageAccount', mock_manage_account_class)
    stub_const('SidekiqWorker', mock_sidekiq_worker_class)
    stub_const('GlobalSidekiqWorker', mock_global_sidekiq_worker_class)
    stub_const('Account', double('Account'))
    stub_const('IntelligentAssignment::Privileges', mock_privileges)

    allow(mock_sidekiq_worker_class).to receive(:enqueue)
    allow(mock_global_sidekiq_worker_class).to receive(:enqueue)
    allow(Account).to receive(:current).and_return(mock_account)
    allow(mock_account).to receive(:account_managers).and_return(mock_account_managers)
    allow(mock_privileges).to receive(:for).with(mock_user).and_return('admin_privileges')

    # Reset the memoized instance variable
    described_class.instance_variable_set(:@account_manager, nil)
  end

  describe 'execute' do
    let(:expected_account_params) do
      {
        account_id: 123,
        account_domain: 'test.freshservice.com',
        user_id: 456,
        user_privileges: 'admin_privileges'
      }
    end

    context 'when operation is create' do
      it 'should enqueue CreateAccount worker with correct args when migrate_data is false' do
        expect(mock_sidekiq_worker_class).to receive(:enqueue).with(
          mock_create_account_class,
          { options: expected_account_params, migrate_data: false }
        )

        described_class.execute(operation: 'create', migrate_data: false)
      end

      it 'should enqueue CreateAccount worker with correct args when migrate_data is true' do
        expect(mock_sidekiq_worker_class).to receive(:enqueue).with(
          mock_create_account_class,
          { options: expected_account_params, migrate_data: true }
        )

        described_class.execute(operation: 'create', migrate_data: true)
      end

      it 'should enqueue CreateAccount worker with migrate_data false when not provided' do
        expect(mock_sidekiq_worker_class).to receive(:enqueue).with(
          mock_create_account_class,
          { options: expected_account_params, migrate_data: false }
        )

        described_class.execute(operation: 'create', migrate_data: false)
      end
    end

    context 'when operation is update' do
      it 'should enqueue ManageAccount worker with update operation and no payload' do
        expect(mock_sidekiq_worker_class).to receive(:enqueue).with(
          mock_manage_account_class,
          { operation: 'update', payload: {}, options: expected_account_params }
        )
        described_class.execute(operation: 'update')
      end

      it 'should enqueue ManageAccount worker with update operation and payload' do
        payload = { domain_name: 'new.freshservice.com' }
        expect(mock_sidekiq_worker_class).to receive(:enqueue).with(
          mock_manage_account_class,
          { operation: 'update', payload: payload, options: expected_account_params }
        )
        described_class.execute(operation: 'update', payload: payload)
      end
    end

    context 'when operation is delete' do
      it 'should enqueue ManageAccount worker with GlobalSidekiqWorker for delete operation' do
        expect(mock_global_sidekiq_worker_class).to receive(:enqueue).with(
          mock_manage_account_class,
          { operation: 'delete', payload: {}, options: expected_account_params }
        )
        described_class.execute(operation: 'delete')
      end
    end

    context 'when operation is unknown' do
      it 'should raise ArgumentError' do
        expect do
          described_class.execute(operation: 'unknown')
        end.to raise_error(ArgumentError, 'Unknown operation: unknown')
      end
    end
  end

  describe 'enqueue_job' do
    let(:expected_account_params) do
      {
        account_id: 123,
        account_domain: 'test.freshservice.com',
        user_id: 456,
        user_privileges: 'admin_privileges'
      }
    end

    it 'should enqueue ManageAccount worker with SidekiqWorker for non-delete operations' do
      payload = { test: 'data' }
      expect(mock_sidekiq_worker_class).to receive(:enqueue).with(
        mock_manage_account_class,
        { operation: 'update', payload: payload, options: expected_account_params }
      )
      described_class.send(:enqueue_job, operation: 'update', payload: payload)
    end

    it 'should enqueue ManageAccount worker with GlobalSidekiqWorker for delete operations' do
      expect(mock_global_sidekiq_worker_class).to receive(:enqueue).with(
        mock_manage_account_class,
        { operation: 'delete', payload: {}, options: expected_account_params }
      )
      described_class.send(:enqueue_job, operation: 'delete', payload: {})
    end

    it 'should use empty hash as default payload' do
      expect(mock_sidekiq_worker_class).to receive(:enqueue).with(
        mock_manage_account_class,
        { operation: 'update', payload: {}, options: expected_account_params }
      )
      described_class.send(:enqueue_job, operation: 'update')
    end
  end

  describe 'enqueue_create_job' do
    let(:expected_account_params) do
      {
        account_id: 123,
        account_domain: 'test.freshservice.com',
        user_id: 456,
        user_privileges: 'admin_privileges'
      }
    end

    it 'should enqueue CreateAccount worker with migrate_data true' do
      expect(mock_sidekiq_worker_class).to receive(:enqueue).with(
        mock_create_account_class,
        { options: expected_account_params, migrate_data: true }
      )
      described_class.send(:enqueue_create_job, migrate_data: true)
    end

    it 'should enqueue CreateAccount worker with migrate_data false' do
      expect(mock_sidekiq_worker_class).to receive(:enqueue).with(
        mock_create_account_class,
        { options: expected_account_params, migrate_data: false }
      )
      described_class.send(:enqueue_create_job, migrate_data: false)
    end
  end

  describe 'account_params' do
    it 'should return correct account parameters' do
      expected_params = {
        account_id: 123,
        account_domain: 'test.freshservice.com',
        user_id: 456,
        user_privileges: 'admin_privileges'
      }
      expect(described_class.send(:account_params)).to eq(expected_params)
    end
  end

  describe 'account_manager' do
    it 'should return the last account manager' do
      expect(described_class.send(:account_manager)).to eq(mock_user)
    end

    it 'should memoize the account manager' do
      expect(mock_account).to receive(:account_managers).once.and_return(mock_account_managers)
      described_class.send(:account_manager)
      described_class.send(:account_manager) # Second call should use memoized value
    end
  end
end
