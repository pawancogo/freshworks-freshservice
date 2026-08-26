# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Itil::AnalyticReports::FeatureUpdate do
  describe '#perform' do
    context 'when account mode is itsm' do
      let(:auth_token) { JWT.encode({}, WorkspaceStrategies::Helpers::Analytics.fetch('client_secret', account_mode: params[:account_mode]), 'HS256') }
      let(:app_name) { WorkspaceStrategies::Helpers::Analytics.fetch('client_name', account_mode: params[:account_mode]) }

      context 'when action is activate_feature' do
        let(:params) { { action: 'activate', acc_id: @account.id, account_mode: @account.mode } }
        let(:url) { Itil::AnalyticReports::Constants::ACCOUNT_ACTIVATION_URL % {account: params[:acc_id]} }

        context 'when subscription state is not suspended' do
          it 'calls activate_account' do
            allow(Account).to receive(:current).and_return(nil)
            expect(HTTParty).to receive(:post).with(
              url,
              {
                headers: { 'Content-Type' => 'application/json', 'auth' => auth_token, 'appName' => app_name },
                timeout: 60
              }
            )
            described_class.new.perform(params)
          end
        end
      end

      context 'when action is deactivate_feature' do
        before do
          @account.subscription.state = 'suspended'
          @account.subscription.sneaky_save_and_clear_cache
        end

        let(:params) { { action: 'deactivate', acc_id: @account.id, account_mode: @account.mode } }
        let(:url) { Itil::AnalyticReports::Constants::ACCOUNT_DEACTIVATION_URL % {account: params[:acc_id]} }

        context 'when subscription state is suspended' do
          it 'calls deactivate_account' do
            allow(Account).to receive(:current).and_return(nil)
            expect(HTTParty).to receive(:post).with(
              url,
              {
                headers: { 'Content-Type' => 'application/json', 'auth' => auth_token, 'appName' => app_name },
                timeout: 60
              }
            )
            described_class.new.perform(params)
          end
        end
      end
    end

    context 'when account mode is msp', account_mode: :msp do
      let(:auth_token) { JWT.encode({}, WorkspaceStrategies::Helpers::Analytics.fetch('client_secret', account_mode: params[:account_mode]), 'HS256') }
      let(:app_name) { WorkspaceStrategies::Helpers::Analytics.fetch('client_name', account_mode: params[:account_mode]) }

      context 'when action is activate_feature' do
        let(:params) { { action: 'activate', acc_id: @account.id, account_mode: @account.mode } }
        let(:url) { Itil::AnalyticReports::Constants::ACCOUNT_ACTIVATION_URL % {account: params[:acc_id]} }

        context 'when subscription state is not suspended' do
          it 'calls activate_account' do
            allow(Account).to receive(:current).and_return(nil)
            expect(HTTParty).to receive(:post).with(
              url,
              {
                headers: { 'Content-Type' => 'application/json', 'auth' => auth_token, 'appName' => app_name },
                timeout: 60
              }
            )
            described_class.new.perform(params)
          end
        end
      end

      context 'when action is deactivate_feature' do
        before do
          @account.subscription.state = 'suspended'
          @account.subscription.sneaky_save_and_clear_cache
        end

        let(:params) { { action: 'deactivate', acc_id: @account.id, account_mode: @account.mode } }
        let(:url) { Itil::AnalyticReports::Constants::ACCOUNT_DEACTIVATION_URL % {account: params[:acc_id]} }

        context 'when subscription state is suspended' do
          it 'calls deactivate_account' do
            allow(Account).to receive(:current).and_return(nil)
            expect(HTTParty).to receive(:post).with(
              url,
              {
                headers: { 'Content-Type' => 'application/json', 'auth' => auth_token, 'appName' => app_name },
                timeout: 60
              }
            )
            described_class.new.perform(params)
          end
        end
      end
    end
  end
end
