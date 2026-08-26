# frozen_string_literal: true

require 'spec_helper'
RSpec.describe FeatureManagement::ErmSyncWorker, type: :worker do
  describe '#perform' do
    it 'calls AccountSyncService with the args found' do
      allow_any_instance_of(Erm::FeatureManagement::ErmEnablementService).to receive(:perform).and_return(true)
      expect_any_instance_of(Erm::FeatureManagement::ErmEnablementService).to receive(:perform).once
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(FeatureManagement::ErmSyncWorker,  { level: :account, plans: [Account.current.plan_name] })
      end
    end
  end
end
