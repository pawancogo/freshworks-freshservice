# frozen_string_literal: true
require 'spec_helper'

describe ContractFeature do

  before(:each) do
    @account.features.contract.create
    @account.clear_account_features_cache
    @account.reload
  end

  context '#post_trigger_signup_callbacks' do
    it 'should seed data for contract feature' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        expect_any_instance_of(ContractFeature).to receive(:push_to_central).and_call_original
        described_class.new.trigger_post_signup_callbacks
        job = Central::SyncWorker.jobs[0]
        job['args'][0]&.delete('current_user_id')
        expect(job['args'][0]).to eq({ model: 'contract_static_property', pipeline: 'central', meta: 'analytics' }.deep_stringify_keys)
        expect(job['class']).to eq('Central::SyncWorker')
      end
    end
  end
end
