# frozen_string_literal: true
require 'spec_helper'

RSpec.describe SlackNotificationHelper, type: :helper do

  describe '#message_for_blocking_activities' do
    it 'should return message with user id for user blocking' do
      args = {
        account_id: @account.id,
        full_domain: @account.full_domain,
        entity: 'User',
        user_id: @account.users.first.id,
        temp: true,
        message: 'User blocked'
      }
      expect(message_for_blocking_activities(args)).to include("User ID: #{args[:user_id]}")
    end

    it 'should return message with Sidekiq Queue for Sidekiq Queue blocking' do
      args = {
        account_id: @account.id,
        full_domain: @account.full_domain,
        entity: 'Sidekiq Queue',
        queue: 'default',
        message: 'Queue blocked'
      }
      expect(message_for_blocking_activities(args)).to include("Sidekiq Queue: #{args[:queue]}")
    end

    it 'should return message with IP Address for IP Address blocking' do
      args = {
        account_id: @account.id,
        full_domain: @account.full_domain,
        entity: 'IP Address',
        ip: '123.456.789.0',
        message: 'IP blocked'
      }
      expect(message_for_blocking_activities(args)).to include("IP Address: #{args[:ip]}")
    end

    it 'should return message with full domain if present' do
      args = {
        account_id: @account.id,
        full_domain: @account.full_domain,
        entity: 'Outgoing Emails',
        full_domain: @account.full_domain,
        message: 'Outgoing emails blocked'
      }
      expect(message_for_blocking_activities(args)).to include("Account URL: #{args[:full_domain]}")
    end
  end

  describe '#send_notification' do
    let(:url) { 'https://slack.com/api/notifications' }
    let(:message) { 'Test notification' }

    it 'should send notification and log response' do
      response = instance_double(HTTParty::Response, code: 200, body: 'OK')
      allow(HTTParty).to receive(:post).and_return(response)
      expect(HTTParty).to receive(:post).with(
        url,
        headers: { 'Content-Type' => 'application/json' },
        body: { text: message }.to_json
      )
      expect(Rails.logger).to receive(:info).with("Slack notification delivery response url: #{url}, status: 200, body: OK")
      send_notification(url, message)
    end

    it 'should rescue and log send notification failure' do
      allow(HTTParty).to receive(:post).and_raise(StandardError.new('Network error'))
      expect(Rails.logger).to receive(:info).with("Fails to send slack notification to url: #{url}, exception: Network error")
      helper.send_notification(url, message)
    end
  end

  describe '#send_block_notification_to_support' do
    let(:cre_account_id) { 12345 }
    let(:cre_slack_url) { 'https://slack.com/api/cre-notifications' }
    let(:regular_slack_url) { 'https://slack.com/api/notifications' }
    let(:args) do
      {
        account_id: cre_account_id,
        full_domain: @account.full_domain,
        entity: 'User',
        user_id: @account.users.first.id,
        temp: false,
        message: 'User blocked'
      }
    end

    before do
      slack_notifications_config = {
        'block_activities_to_support' => regular_slack_url,
        'block_activities_to_support_cre' => cre_slack_url
      }
      allow(AppConfig).to receive(:[]).with('slack_notifications').and_return(slack_notifications_config)
      response = instance_double(HTTParty::Response, code: 200, body: 'OK')
      allow(HTTParty).to receive(:post).and_return(response)
      allow(Rails.logger).to receive(:info)
    end

    context 'when account_id is in CreAccountConstants.account_ids' do
      it 'sends notification to CRE Slack channel' do
        allow(CreAccountConstants).to receive(:account_ids).and_return([cre_account_id, 67890])
        expect(helper).to receive(:send_notification).with(regular_slack_url, anything).once
        expect(helper).to receive(:send_notification).with(cre_slack_url, anything).once
        helper.send_block_notification_to_support(args)
      end
    end

    context 'when account_id is not in CreAccountConstants.account_ids' do
      it 'does not send notification to CRE Slack channel' do
        allow(CreAccountConstants).to receive(:account_ids).and_return([67890, 11111])
        expect(helper).to receive(:send_notification).with(regular_slack_url, anything).once
        expect(helper).not_to receive(:send_notification).with(cre_slack_url, anything)
        helper.send_block_notification_to_support(args)
      end
    end
  end
end
