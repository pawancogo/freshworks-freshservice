# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Portal::RtsConfigBuilder, type: :unit do
  let(:account) { double('Account', id: 940006083) }
  let(:user) { double('User', id: 56124) }
  let(:bot) do
    double(
      'ChatbotSetting',
      rts_account_id: '1OGQ4QYZK7',
      rts_key: 'super-secret-key'
    )
  end

  before do
    allow(account).to receive(:chatbot_setting).and_return(bot)
    allow(SecureRandom).to receive(:uuid).and_return('670fa1c5-921b-42b2-b1e6-447949144040')
    stub_const('ConvUiConfig', 'rts_url' => 'https://rts-staging.freshworksapi.com')
    allow(JWT).to receive(:encode).and_return('jwt-token')
  end

  describe '#build' do
    subject(:result) { described_class.new(account: account, user: user).build }

    it 'returns a hash with all five keys' do
      expect(result.keys).to match_array(%i[token accountId url userId channelName])
    end

    it 'sets accountId to bot.rts_account_id' do
      expect(result[:accountId]).to eq('1OGQ4QYZK7')
    end

    it 'sets url from ConvUiConfig' do
      expect(result[:url]).to eq('https://rts-staging.freshworksapi.com')
    end

    it 'sets userId to va-on-portal-<user_id>' do
      expect(result[:userId]).to eq('va-on-portal-56124')
    end

    it 'sets channelName to fs_va_on_portal_<user_id>_<account_id>_<uuid>' do
      expect(result[:channelName]).to eq('fs_va_on_portal_56124_940006083_670fa1c5-921b-42b2-b1e6-447949144040')
    end

    it 'matches the channelName format expected by the validator' do
      expect(result[:channelName]).to match(
        /\Afs_va_on_portal_\d+_\d+_[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\z/
      )
    end

    it 'sets token from JWT.encode using rts_key as the secret' do
      expect(JWT).to receive(:encode).with(
        { accId: '1OGQ4QYZK7', userId: 'va-on-portal-56124' },
        'super-secret-key'
      ).and_return('jwt-token')
      expect(result[:token]).to eq('jwt-token')
    end

    context 'when the account has no chatbot_setting' do
      before { allow(account).to receive(:chatbot_setting).and_return(nil) }

      it 'returns an empty hash' do
        expect(result).to eq({})
      end

      it 'does not call JWT.encode' do
        expect(JWT).not_to receive(:encode)
        result
      end
    end

    context 'when user is nil' do
      subject(:result) { described_class.new(account: account, user: nil).build }

      it 'falls back to a uuid for userId' do
        expect(SecureRandom).to receive(:uuid).at_least(:once).and_return('uuid-fallback')
        expect(result[:userId]).to eq('uuid-fallback')
      end

      it 'still produces a channelName with a blank user segment' do
        expect(result[:channelName]).to eq('fs_va_on_portal__940006083_670fa1c5-921b-42b2-b1e6-447949144040')
      end
    end
  end
end
