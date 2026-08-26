# frozen_string_literal: true
require 'spec_helper'

describe FreddyInsightsFeature do
  before(:each) do
    @account.features.freddy_insights.destroy if @account.features_included?(:freddy_insights)
    @account.roles.find_by(default: true, name: Itil::RolesConstants::FREDDY_INSIGHTS_ROLE_NAME)&.destroy!
    @account.clear_account_features_cache
    @account.reload
  end

  context 'after_create callbacks' do
    it 'calls setup_freddy_insights' do
      expect(::Account.current).to receive(:setup_freddy_insights)
      @account.features.freddy_insights.create
    end

    it 'enqueues SetupFreddyInsightsWorker when setup_freddy_insights is called' do
      expect(::SidekiqWorker).to receive(:enqueue).with(::SetupFreddyInsightsWorker, {})
      @account.setup_freddy_insights
    end

    context 'when try_higher_plan flag is true' do
      it 'enables freddy_insights toggle in config' do
        allow(Account.current).to receive(:try_higher_plan_enabled?).and_return(true)
        @account.features.freddy_insights.create
        config = @account.reload.configs.freddy
        expect(config.config[:freddy_insights]).to eq(true)
      end
    end

    context 'when try_higher_plan flag is false' do
      it 'does not enable freddy_insights toggle in config' do
        allow(Account.current).to receive(:try_higher_plan_enabled?).and_return(false)
        @account.features.freddy_insights.create
        config = @account.reload.configs.freddy
        expect(config&.config&.key?(:freddy_insights)).not_to be true
      end
    end
  end
end
