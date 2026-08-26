# frozen_string_literal: true

require 'spec_helper'
RSpec.describe VirtualAgent::App::ServiceBotSlack do

  def slack_app_double
    double('Slack', name: :service_bot_slack, configs: { mandate_business_rules: true, channel_id: 7839866231326601953 }.with_indifferent_access )
  end
  describe '#user_oauth_url' do
    it 'returns the oauth_url' do
      expected = "#{SERVICE_BOT_CONFIG[:freshchannel][:install_host]}/api/v2/webhook/slack/redirect/#{SERVICE_BOT_CONFIG[:slack][:app_id]}?channel_id=7839866231326601953&app_version=#{VirtualAgent::App::ServiceBotSlack::APP_VERSION}"
      expect(VirtualAgent::App::ServiceBotSlack.new(installed_app: slack_app_double).user_oauth_url).to eq(expected)
    end
  end

  describe '#channel_id' do
    it 'returns the channel_id' do
      expect(VirtualAgent::App::ServiceBotSlack.new(installed_app: slack_app_double).channel_id).to eq(slack_app_double.configs[:channel_id])
    end
  end

  describe '#mandate_business_rules' do
    it 'returns mandate_business_rules' do
      workspace_resource = double(
        Integrations::IntegratedResource,
        remote_integratable_id: 'ABCD1234',
        config_data: {
          mandate_business_rules: true
        }
      )
      allow(workspace_resource).to receive(:configs).and_return(workspace_resource.config_data)
      allow(ServiceBot::Slack::CurrentWorkspace).to receive(:new).with(workspace_id: 'ABCD1234').and_return(workspace_resource)
      expect(VirtualAgent::App.new(app: slack_app_double, workspace_id: 'ABCD1234').mandate_business_rules?).to eq(slack_app_double.configs[:mandate_business_rules])
    end
  end

  describe '#setup_completed' do
    it 'returns setup_completed' do
      expect(VirtualAgent::App::ServiceBotSlack.new(installed_app: slack_app_double).setup_completed?).to eq(slack_app_double.configs[:setup_completed])
    end
  end

  describe '#workspace_id' do
    it 'returns workspace_id' do
      workspace_resource = double('Integrations::IntegratedResource', configs: {setup_completed: true, mandate_business_rules: true, channel_id: 1234}, remote_integratable_id: 'ABCD1234')
      expect(VirtualAgent::App::ServiceBotSlack.new(installed_app: workspace_resource).workspace_id).to eq(workspace_resource.remote_integratable_id)
    end
  end

  describe '#whitelist_groups' do
    context 'when slack groups api return list of channels' do
      it 'slices and returns id, channel_name, is_whitelisted fields' do
        @account.make_current
        allow(ServiceBot::Actions::SlackGroups).to receive(:new).and_return(double('SlackGroups', call: slack_groups_response))
        expect(VirtualAgent::App.new(name: 'service_bot_slack').groups).to eq([{ "id" => "7839866231326721014", "channel_name" => "servicebot-private-channel", "channel_id" => "C04G9NQ5NSJ", "realm_channel_name" => "servicebot-private-channel", "realm_channel_id" => "C04G9NQ5NSJ", "type" => "PRIVATE", "is_archived" => false, "is_whitelisted" => true }, { "id" => "7839866231326721174", "channel_name" => "global-help", "channel_id" => "C04UL6WU41X", "realm_channel_name" => "global-help", "realm_channel_id" => "C04UL6WU41X", "type" => "PUBLIC", "is_archived" => false, "is_whitelisted" => false }])
      end
    end

    context 'when slack groups api return nil' do
      it 'returns nil' do
        @account.make_current
        allow(ServiceBot::Actions::SlackGroups).to receive(:new).and_return(double('SlackGroups', call: nil))
        expect(VirtualAgent::App.new(name: 'service_bot_slack').groups).to eq([])
      end
    end

    context 'when slack groups api throws exception' do
      it 'returns nil' do
        @account.make_current
        allow(ServiceBot::Actions::SlackGroups).to receive(:new).and_raise(StandardError)
        expect(VirtualAgent::App.new(name: 'service_bot_slack').groups).to eq([])
      end
    end
  end

  def slack_groups_response
    [
      {
        "id" => "7839866231326721014",
        "realm_channel_id" => "C04G9NQ5NSJ",
        "realm_channel_name" => "servicebot-private-channel",
        "type" => "PRIVATE",
        "is_archived" => false,
        "is_bot_present" => true,
        "is_whitelisted" => true
      },
      {
        "id" => "7839866231326721174",
        "realm_channel_id" => "C04UL6WU41X",
        "realm_channel_name" => "global-help",
        "type" => "PUBLIC",
        "is_archived" => false,
        "is_bot_present" => true,
        "is_whitelisted" => false
      }
    ]
  end
end
