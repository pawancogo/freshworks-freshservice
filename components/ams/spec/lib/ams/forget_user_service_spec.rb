# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ams::ForgetUserService do
  context '#perform' do
    let(:user) { add_new_user(@account) }
    let(:forget_user_url) do
      "#{Ams::Constants::CHANNEL_ENDPOINTS[:forget_user] % { a_id: ams_config[:config][:ams_account_id], user_id: user.id }}"
    end

    let(:ams_config) { @ams_config ||= save_alert_config }

    def ams_token
      data = {
        ams_account_id: ams_config[:config][:ams_account_id],
        fs_account_id: ams_config[:account_id],
        timestamp: Time.zone.now.iso8601
      }
      JWT.encode(data, ams_config[:config][:secret])
    end

    it 'should invoke ams if alert management is enabled' do
      @account.features.alert_management.create unless @account.features_included?(:alert_management)
      save_alert_config unless ams_config
      expect_any_instance_of(Ams::ProxyService).to receive(:initialize).with({ }, forget_user_url, :PUT)
      expect_any_instance_of(Ams::ProxyService).to receive(:perform).once.and_return('')
      Ams::ForgetUserService.new(user_id: user.id).perform
    end

    it 'should invoke ams if alert management is disabled but account is still in retention period' do
      @account.features.alert_management.destroy! if @account.features_included?(:alert_management)
      save_alert_config unless ams_config
      expect_any_instance_of(Ams::ProxyService).to receive(:perform).once.and_return('')
      Ams::ForgetUserService.new(user_id: user.id).perform
    end

    it 'should not invoke ams if alert management is disabled and retention period is also over' do
      @account.features.alert_management.destroy! if @account.features_included?(:alert_management)
      Config.destroy_alert_management!
      expect_any_instance_of(Ams::ProxyService).to receive(:perform).never.and_return(nil)
      Ams::ForgetUserService.new(user_id: user.id).perform
    end
  end
end
