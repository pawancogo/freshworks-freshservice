# frozen_string_literal: true
require 'spec_helper'

RSpec.describe MobileFooterUrlEmailNotifications, type: :helper do
  let(:language) { 'de' }
  let(:recipient) { add_test_agent(@account, { language: language }) }
  let(:params) { {} }

  before_all do
    @account.make_current
  end

  describe 'construct_mobile_url placeholder text' do
    context 'when notification_type is NEW_TICKET' do
      it 'sets agent mobile footer' do
        result = described_class.construct_mobile_url(params, EmailNotification::NEW_TICKET, recipient: recipient)
        url_text = I18n.t("mobile.placeholders.agent_new_ticket", ios_url: described_class::IOS_APP_URL, android_url: described_class::ANDROID_APP_URL, locale: language)
        expect(result['mobile_url']).to eq(url_text)
      end

      it 'sets requester mobile footer' do
        result = described_class.construct_mobile_url(params, EmailNotification::NEW_TICKET, false, recipient: recipient)
        url_text = I18n.t("mobile.placeholders.requester_new_ticket", ios_url: described_class::IOS_APP_URL, android_url: described_class::ANDROID_APP_URL, locale: language)
        expect(result['mobile_url']).to eq(url_text)
      end
    end

    context 'when notification_type is SLA_VIOLATION' do
      it 'sets response sla footer for first response violation' do
        result = described_class.construct_mobile_url(params, EmailNotification::FIRST_RESPONSE_SLA_VIOLATION, recipient: recipient)
        url_text = I18n.t('mobile.placeholders.response_sla', ios_url: described_class::IOS_APP_URL, android_url: described_class::ANDROID_APP_URL, locale: language)
        expect(result['mobile_url']).to eq(url_text)
      end

      it 'sets response sla footer for resolution time violation' do
        result = described_class.construct_mobile_url(params, EmailNotification::RESOLUTION_TIME_SLA_VIOLATION, recipient: recipient)
        url_text = I18n.t('mobile.placeholders.response_sla', ios_url: described_class::IOS_APP_URL, android_url: described_class::ANDROID_APP_URL, locale: language)
        expect(result['mobile_url']).to eq(url_text)
      end
    end

    context 'Invalid scenario' do
      it 'does not set mobile_url for unknown notification type' do
        result = described_class.construct_mobile_url(params, :unknown_type, true)
        expect(result['mobile_url']).to be_nil
      end

      it 'handles null recipient gracefully for new ticket' do
        result = described_class.construct_mobile_url(params, EmailNotification::NEW_TICKET, true)
        url_text = I18n.t("mobile.placeholders.agent_new_ticket", ios_url: described_class::IOS_APP_URL, android_url: described_class::ANDROID_APP_URL, locale: nil)
        expect(result['mobile_url']).to eq(url_text)
      end
    end
  end
end
