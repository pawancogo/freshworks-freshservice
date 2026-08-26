# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ExecutiveInsightsRoleFeature, type: :model do
  before do
    @account.features.executive_insights_role.destroy if @account.features_included?(:executive_insights_role)
    @account.clear_account_features_cache
    @account.reload
  end

  describe 'after_create callbacks' do
    before do
      allow(SidekiqWorker).to receive(:enqueue)
    end

    it 'enqueues ExecutiveInsightsRoleCreationWorker' do
      expect(SidekiqWorker).to receive(:enqueue).with(ExecutiveInsightsRoleCreationWorker, {})
      @account.features.executive_insights_role.create
    end
  end

  describe 'after_destroy callbacks' do
    before do
      allow(SidekiqWorker).to receive(:enqueue)
      @account.features.executive_insights_role.create
      @account.clear_account_features_cache
      @account.reload
    end

    it 'enqueues ExecutiveInsightsRoleDowngradeWorker' do
      feature = @account.features.executive_insights_role
      expect(SidekiqWorker).to receive(:enqueue).with(ExecutiveInsightsRoleDowngradeWorker, {})
      feature.destroy
    end
  end
end
