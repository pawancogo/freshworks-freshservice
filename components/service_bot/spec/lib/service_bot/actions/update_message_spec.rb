# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Actions::UpdateMessage, type: :service do
  def payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: {
        channel_type: 'slack',
        channel_thread_id: '1234',
        group_id: '1234',
        user_email: @agent.email,
        stream_id: 'stream-xyz'
      },
      template: :user_marked_helpful,
      template_params: { user_name: @agent.name }
    ).dm_payload
  end

  it 'posts the message' do
    @agent.make_current
    stub_request(:put, "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/ext-messages/stream-xyz").to_return(body: {}.to_json, status: 200)
    expect(ServiceBot::Actions::UpdateMessage.new(payload: payload).call).to be_truthy
  end

  it 'logs error when API call fails' do
    @agent.make_current
    allow(Rails.logger).to receive(:info)
    expect(Rails.logger).to receive(:error).with(/Freshconnect API call failed/)
    allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_raise(StandardError.new('Connection failed'))
    ServiceBot::Actions::UpdateMessage.new(payload: payload).call
  end
  describe '#jwt_payload' do
    context 'when send_as is passed' do
      it 'composes the jwt payload with send_as' do
        update_message = ServiceBot::Actions::UpdateMessage.new(payload: {}, send_as: 'sample@freshservice.com')
        expect(update_message.send(:jwt_payload)).to include({
          product: "freshservice",
          product_account_id: @account.id,
          is_server: true,
          user_email: "sample@freshservice.com"
        })
      end
    end
  end

  # GChat streaming uses +<space_id>.<msg_id>+ ids that include dots, whereas
  # Slack uses bare TS strings. ERB::Util.url_encode lets both pass through.
  describe '#url stream_id encoding' do
    it 'passes slack-style stream ids through unchanged' do
      update_message = ServiceBot::Actions::UpdateMessage.new(payload: { stream_id: '1681907106335' })
      url = update_message.send(:url)
      expect(url).to end_with('/api/collab/v1/ext-messages/1681907106335')
    end

    it 'preserves the dots in gchat-style <space_id>.<msg_id> stream ids' do
      update_message = ServiceBot::Actions::UpdateMessage.new(payload: { stream_id: 'spaces_AAAA.messages_M1' })
      url = update_message.send(:url)
      expect(url).to end_with('/ext-messages/spaces_AAAA.messages_M1')
    end

    it 'url-encodes any slashes that slip through' do
      update_message = ServiceBot::Actions::UpdateMessage.new(payload: { stream_id: 'spaces/AAAA/messages/M1' })
      url = update_message.send(:url)
      expect(url).to end_with('/ext-messages/spaces%2FAAAA%2Fmessages%2FM1')
    end
  end
end
