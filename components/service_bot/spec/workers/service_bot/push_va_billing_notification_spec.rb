# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::PushVaBillingNotification do
  let(:obj) { described_class.new }

  describe '#call' do
    it 'calls push_email_notification and push_va_notification' do
      expect(obj).to receive(:push_email_notification)
      expect(obj).to receive(:push_va_notification)
      obj.call
    end
  end

  describe '#push_email_notification' do
    it 'sends email notifications to admins' do
      expect(CustomMailer).to receive(:post).with(hash_including(subject: I18n.t('answer_bot.templates.va_billing_email.subject'))).and_return(double(deliver_custom: true))
      obj.send(:push_email_notification)
    end
  end

  describe '#push_va_notification' do
    it 'sends VA notifications to admins' do
      allow(@account).to receive(:current).and_return(account)
      allow(account).to receive(:msteams_app).and_return(true)
      allow(account).to receive(:slack_app).and_return(true)
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).twice.and_return(double(call: true))
      obj.send(:push_va_notification)
    end
  end

  describe '#Does not push_va_notification' do
    it 'does not sends VA notifications to admins' do
      allow(@account).to receive(:current).and_return(account)
      allow(account).to receive(:msteams_app).and_return(false)
      allow(account).to receive(:slack_app).and_return(false)
      expect(ServiceBot::Actions::PostMessage).not_to receive(:new).with(payload: anything)
      obj.send(:push_va_notification)
    end
  end

  describe '#teams_notification_payload' do
    it 'returns the correct payload for MS Teams' do
      @agent.make_current
      expected_payload = { is_markdown: true, body: { 'MS_TEAMS' => { 'type' => 'ADAPTIVE_CARD', 'card_info' => { 'type' => 'AdaptiveCard', 'body' => [{ 'type' => 'Container', 'items' => [{ 'type' => 'TextBlock', 'text' => "Hi #{@agent.name}, \n\nWe wanted to give you a quick heads-up that you've used 80% of your allocated Freddy AI Agent sessions. \nIf you'd like more information on increasing your limit, please reach out to your Customer Success Manager or contact [support.freshservice.com](https://support.freshservice.com). \nLet us know how we can help! \n\nBest, \nTeam Freshservice", 'weight' => 'Default', 'wrap' => true }] }], '$schema' => 'http://adaptivecards.io/schemas/adaptive-card.json', 'version' => '1.4', 'msteams' => { 'width' => 'Full' } } } }, realm: 'ms_teams', user_email: @agent.email, act_as: 'bot' }
      expect(obj.send(:teams_notification_payload)).to eq(expected_payload)
    end
  end

  describe '#slack_notification_payload' do
    it 'returns the correct payload for Slack' do
      @agent.make_current
      expected_payload = { is_markdown: false, body: { 'SLACK' => { 'text' => "Hi #{@agent.name}, \n\nWe wanted to give you a quick heads-up that you've used 80% of your allocated Freddy AI Agent sessions. \nIf you'd like more information on increasing your limit, please reach out to your Customer Success Manager or contact <https://support.freshservice.com|support.freshservice.com>. \nLet us know how we can help! \n\nBest, \nTeam Freshservice", 'blocks' => [{ 'type' => 'section', 'text' => { 'type' => 'mrkdwn', 'text' => "Hi #{@agent.name}, \n\nWe wanted to give you a quick heads-up that you've used 80% of your allocated Freddy AI Agent sessions. \nIf you'd like more information on increasing your limit, please reach out to your Customer Success Manager or contact <https://support.freshservice.com|support.freshservice.com>. \nLet us know how we can help! \n\nBest, \nTeam Freshservice" } }] } }, realm: 'slack', user_email:  @agent.email, realm_thread_id: nil, realm_workspace_id: nil, reference_id: nil }
      expect(obj.send(:slack_notification_payload)).to eq(expected_payload)
    end
  end
end
