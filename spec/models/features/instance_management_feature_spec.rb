# frozen_string_literal: true
require 'spec_helper'

describe InstanceManagementFeature do

  before(:each) do
    @account.features.instance_management.create
    @account.clear_account_features_cache
    @account.reload
  end

  before do
    InstanceManagement::ClonedInstance.create_default_instance
  end

  context '#post_trigger_signup_callbacks' do
    it 'Should create default instance' do
      expect(InstanceManagement::ClonedInstance).to receive(:create_default_instance)
      described_class.new.trigger_post_signup_callbacks
    end
  end

  context '#post_destroy callbacks' do
    it 'should not enqueue worker to soft_delete sandbox' do
      @account.features.instance_management.destroy
      expect(Sidekiq::Queues.jobs_by_worker['InstanceManagement::UpdateClonedInstances'].count).to eq(0)
    end

    it 'should enqueue worker to soft_delete sandbox with deleted_via feature_removed' do
      FactoryBot.create(:cloned_instance, cloned_account_id: Faker::Number.number(digits: 4))
      @account.features.instance_management.destroy
      jobs = Sidekiq::Queues.jobs_by_worker['InstanceManagement::UpdateClonedInstances']
      expect(jobs.count).to eq(1)
      args = jobs.first['args'].first
      expect(args['action']).to eq('soft_delete')
      expect(args['deleted_via']).to eq('feature_removed')
    end
  end
end
