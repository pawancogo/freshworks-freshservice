# frozen_string_literal: true
require 'spec_helper'

describe PurchaseOrderFeature do

  before(:each) do
    @account.features.purchase_order.create
    @account.clear_account_features_cache
    @account.reload
  end

  context '#post_trigger_signup_callbacks' do
    it 'Should seed data' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        expect_any_instance_of(PurchaseOrderFeature).to receive(:seed_data).and_call_original
        described_class.new.trigger_post_signup_callbacks
        job = Central::SyncWorker.jobs[0]
        job['args'][0]&.delete('current_user_id')
        expect(job['args'][0]).to eq({ model: 'purchase_order_static_property', pipeline: Central::Sync::Constants::PIPELINE[0], meta: Central::Sync::Constants::RESYNC_META }.deep_stringify_keys)
        expect(job['class']).to eq('Central::SyncWorker')
      end
    end
  end

  context 'when account is not cloned, not sandbox, and no Thread.current[:account_clone]' do
    it 'calls SeedFu::PopulateSeed.populate with specific arguments' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        allow(account).to receive(:cloned_account?).and_return(false)
        allow(account).to receive(:sandbox_account?).and_return(false)
        Thread.current[:account_clone] = nil
        allow(SeedFu::PopulateSeed).to receive(:populate)
        expect_any_instance_of(PurchaseOrderFeature).to receive(:seed_data).and_call_original
        described_class.new.trigger_post_signup_callbacks
        expect(SeedFu::PopulateSeed).to have_received(:populate).with(
          Itil::FeatureConstants::FIXTURE_PATHS,
          ['813_purchase_order_email_notification.rb', '814_purchase_order.rb']
        )
      end
    end
  end

  context 'when account is either cloned, sandbox, or Thread.current[:account_clone]' do
    it 'does not call SeedFu::PopulateSeed.populate with specific arguments' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        allow(account).to receive(:cloned_account?).and_return(true)
        allow(account).to receive(:sandbox_account?).and_return(false)
        Thread.current[:account_clone] = nil
        allow(SeedFu::PopulateSeed).to receive(:populate)
        expect_any_instance_of(PurchaseOrderFeature).to receive(:seed_data).and_call_original
        described_class.new.trigger_post_signup_callbacks
        expect(SeedFu::PopulateSeed).not_to have_received(:populate).with(
          Itil::FeatureConstants::FIXTURE_PATHS,
          ['813_purchase_order_email_notification.rb', '814_purchase_order.rb']
        )
      end
    end
  end
end
