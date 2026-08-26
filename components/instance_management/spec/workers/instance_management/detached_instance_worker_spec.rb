# frozen_string_literal: true
require 'rails_helper'

RSpec.describe InstanceManagement::DetachedInstanceWorker, type: :worker do
  let(:worker) { described_class.new }
  let(:args) do
    {
      account_id: 1,
      current_user_email: 'user@example.com',
      instance_mapping_id: 42,
      acts_as_tenant: true,
      detached_clone: true
    }
  end

  before do
    allow(args).to receive(:deep_symbolize_keys!).and_return(args)
    allow(worker).to receive(:set_source_context)
    allow(MigrationService::Steps::OrganizeWs::ApiNamePopulator).to receive(:try_enqueue_api_name_populator)
    allow(GlobalSidekiqWorker).to receive(:enqueue)
    allow(Account).to receive(:current).and_return(double('Account'))
    allow(Sharding).to receive(:select_shard_of).and_yield
  end

  it 'calls set_source_context with args' do
    expect(worker).to receive(:set_source_context).with(args)
    worker.perform(args)
  end

  it 'calls try_enqueue_api_name_populator with Account.current and context' do
    expect(MigrationService::Steps::OrganizeWs::ApiNamePopulator).to receive(:try_enqueue_api_name_populator).with(Account.current, 'DetachCloneParentPopulation', sync_population: true)
    worker.perform(args)
  end

  it 'enqueues ClonedInstanceWorker with correct args' do
    expect(GlobalSidekiqWorker).to receive(:enqueue).with(InstanceManagement::ClonedInstanceWorker, hash_including(account_id: 1, current_user_email: 'user@example.com', instance_mapping_id: 42, acts_as_tenant: true))
    worker.perform(args)
  end

  it 'logs exception if error is raised' do
    allow(worker).to receive(:set_source_context).and_raise(StandardError.new('fail!'))
    expect(::Utils::TaggedLogger).to receive(:info).with(/fail!/, 'Exception', 'PopulateApiName', 'Worker', nrel: 1)
    expect(::Utils::TaggedLogger).to receive(:info).with(/backtrace/, 'Exception', 'PopulateApiName', 'Worker')
    worker.perform(args)
  end

  describe '#set_source_context' do
    let(:worker) { described_class.new }
    let(:args) { { account_id: 1, current_user_email: 'user@example.com' } }
    let(:account) { double('Account', id: 1, users: double('Users')) }
    let(:user) { double('User') }

    before do
      allow(Account).to receive(:fetch_by_id).and_return(account)
      allow(Account).to receive(:current).and_return(account)
      allow(account.users).to receive(:find_by).with(email: 'user@example.com').and_return(user)
      allow(user).to receive(:make_current).and_return(user)
      allow(ActsAsTenant).to receive(:current_tenant=)
    end

    it 'sets the correct account and user for different account_id and user email' do
      args = { account_id: 42, current_user_email: 'another@example.com' }
      account = double('Account', id: 42, users: double('Users'))
      user = double('User')
      allow(Account).to receive(:fetch_by_id).with(42).and_return(account)
      allow(account).to receive(:make_current).and_return(account)
      allow(Account).to receive(:current).and_return(account)
      allow(account.users).to receive(:find_by).with(email: 'another@example.com').and_return(user)
      allow(user).to receive(:make_current).and_return(user)
      expect(ActsAsTenant).to receive(:current_tenant=).with(account)
      described_class.new.send(:set_source_context, args)
    end
  end
end
