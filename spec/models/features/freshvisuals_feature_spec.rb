# frozen_string_literal: true
require 'spec_helper'

describe FreshvisualsFeature do

  before(:each) do
    @account.features.freshvisuals.create
    @account.clear_account_features_cache
    @account.reload
  end

  context '#post_trigger_signup_callbacks' do
    it 'Successfully call trigger_post_signup_callbacks and enqueue FeatureUpdate worker for the FreshvisualsFeature' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        allow_any_instance_of(Account).to receive(:access_only_analytics?).and_return(false)
        allow_any_instance_of(Account).to receive(:sync_freshvisuals_config?).and_return(false)
        described_class.new.trigger_post_signup_callbacks
        job = Itil::AnalyticReports::FeatureUpdate.jobs[0]
        job['args'][0]&.delete('current_user_id')
        expect(job['args'][0]).to eq({ action: 'activate', acc_id: account.id, migration_required: false, skip_shard: true, account_mode: account.mode }.deep_stringify_keys)
        expect(job['class']).to eq('Itil::AnalyticReports::FeatureUpdate')
      end
    end

    it 'Successfully call trigger_post_signup_callbacks and enqueue FreshvisualConfigWorker worker for the FreshvisualsFeature' do
        allow_any_instance_of(Account).to receive(:access_only_analytics?).and_return(true)
        allow_any_instance_of(Account).to receive(:sync_freshvisuals_config?).and_return(true)
        expect_any_instance_of(Reports::FreshvisualConfigWorker).to receive(:perform).and_return(true)
        described_class.new.trigger_post_signup_callbacks
    end
    end
end
