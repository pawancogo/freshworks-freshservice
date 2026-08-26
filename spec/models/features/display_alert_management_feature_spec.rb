# frozen_string_literal: true
require 'spec_helper'
require(Rails.root.join('components/ams/spec/helpers/ams/configs_helper.rb'))

describe DisplayAlertManagementFeature do
  include Ams::ConfigsHelper
  include WorkspaceHelper

  before(:each) do
    @account.features.display_alert_management.destroy
    @account.features.alert_management.destroy
    Config.destroy_alert_management!
    @account.reload
    @account.reset_feature_from_cache_variable
  end

  context '#create' do
    context '#create_or_sync_workspaces' do
      it 'should sync all workspaces when alert_ams_secondary_ws? is true' do
        allow(Account.current).to receive(:alert_ams_secondary_ws?).and_return(true)
        allow_any_instance_of(DisplayAlertManagementFeature).to receive(:ams_config_exist?).and_return(true)
        workspace = double('Workspace', display_id: Faker::Number.number)
        allow_any_instance_of(DisplayAlertManagementFeature).to receive(:workspace).and_return(workspace)

        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          @account.features.display_alert_management.create
          enqueued_jobs = Ams::WorkspaceWorker.jobs

          expect(enqueued_jobs.length).to eq(1)
          job_args = enqueued_jobs.first['args'].first
          expect(job_args).to include('action' => 'sync')
        end
      end
    end

    it 'should not create ams feature for accounts' do
      @account.features.display_alert_management.create
      @account.reload
      @account.reset_feature_from_cache_variable
      expect(@account.features_included?(:alert_management)).to be_falsey
    end

    it 'should create alert_management feature if config is present' do
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      Config.clear_cache_for(:alert_management)
      save_alert_config
      @account.features.display_alert_management.create
      @account.reload
      @account.reset_feature_from_cache_variable
      expect(@account.features_included?(:alert_management)).to be_truthy
    end
  end

  context 'when a account upgrades' do
    it 'should not enqueues a Ams::WorkspaceWorker' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        allow_any_instance_of(Account).to receive(:new_signup?).and_return(true)
        @account.features.display_alert_management.create
        enqueued_jobs = Ams::WorkspaceWorker.jobs
        expect(enqueued_jobs.length).to eq(0)
      end
    end
  end

  context '#destroy' do
    it 'should remove ams feature' do
      allow_any_instance_of(DisplayAlertManagementFeature).to receive(:ams_config_exist?).and_return(true)
      @account.features.alert_management.create
      @account.features.display_alert_management.create
      @account.features.display_alert_management.destroy
      @account.reload
      @account.reset_feature_from_cache_variable
      expect(@account.features_included?(:alert_management)).to be_falsey
    end
  end

  context '#post_trigger_signup_callbacks' do
    it 'should create alert management feature' do
      allow_any_instance_of(DisplayAlertManagementFeature).to receive(:ams_config_exist?).and_return(true)
      expect_any_instance_of(DisplayAlertManagementFeature).to receive(:create_alert_management_feature).and_call_original
      described_class.new.trigger_post_signup_callbacks
      expect(@account.features_included?(:alert_management)).to be_truthy
    end
  end
end
