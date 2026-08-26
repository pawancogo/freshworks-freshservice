# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::Message::Gchat::VaNotConfigured, type: :unit do
  def params(scope: 'DM', group_id: nil)
    {metadata: {source: scope, requestTag: "0b123a51-d406-46a6-913b-59a98784e993"}, app_users: [{role: 1, user_id: 7839866231326643000, profile: {is_oauth_done: 1, timezone: "Asia/Kolkata", bot: false, profile_id: 7839866231326643000, name: "gnanasuriyan.gnanaoli", is_bot: false, profile_unique_id: "sample@freshservice.com", external_user_id: "U029VB1PUSF"}}], app_user_ids: [7839866231326643000], received_at: 1629394566561, client: {channel_unique_id: "T029NCQJDAA", account_id: 1, account_domain: "surya-servicebot-staging-aug-2.freshmrr.com", account_cname: "", org_id: 342181577263614200, name: "surya-freshmrr-service-bot-staging", owner_application_id: 3, channel_id: 7839866231326566000, application_id: 15}, event: "event", channel_type: "GCHAT", bundle: {type: "None"}, request_id: "0b123a51-d406-46a6-913b-59a98784e993", channel_message_id: "1629394565.000500", ext_conversation_id: "D029V5WR1AN", version: "channel", id: "gchat", user_email: "sample@freshservice.com", message: "Test", group_id: group_id}
  end

  context 'when event is APP_MENTION' do
    it 'sends message to group scope' do
      stub_request(:post, "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/ext-messages").to_return(body: {}.to_json, status: 200)
      @agent.make_current
      expect(ServiceBot::Message::Gchat::VaNotConfigured.new(params: params(scope: 'GROUP', group_id: 1234)).call.body).to eq('{}')
    end
  end

  context 'when event is MESSAGE_RECEIVED' do
    it 'sends message to dm scope' do
      stub_request(:post, "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/ext-messages").to_return(body: {}.to_json, status: 200)
      @agent.make_current
      expect(ServiceBot::Message::Gchat::VaNotConfigured.new(params: params(scope: 'DM')).call.body).to eq('{}')
    end
  end
end
