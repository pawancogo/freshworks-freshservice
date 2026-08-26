# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Actions::PostMessage do
  def payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: {
        channel_type: 'slack',
        channel_thread_id: '1234',
        group_id: '1234',
        user_email: @agent.email
      },
      template: :user_marked_helpful,
      template_params: { user_name: @agent.name }
    ).channel_payload
  end

  it 'posts the message' do
    @agent.make_current
    # stub
    stub_request(:post, "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/ext-messages").to_return(body: {}.to_json, status: 200)
    # stub
    expect(ServiceBot::Actions::PostMessage.new(payload: payload).call).to be_truthy
  end

  context 'when partner migration is enabled' do
    it 'does not post the message' do
      @agent.make_current
      allow(Current::PartnerMigration).to receive(:partner_migration_enabled?).and_return(true)
      stub_request(:post, "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/ext-messages")

      post_message = ServiceBot::Actions::PostMessage.new(payload: payload)
      result = post_message.call

      expect(result).to be_nil
      expect(WebMock).not_to have_requested(:post, "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/ext-messages")
    end
  end

  describe '#jwt_payload' do
    context 'when send_as is passed' do
      it 'composes the jwt payload with send_as' do
        post_message = ServiceBot::Actions::PostMessage.new(payload: {}, send_as: 'sample@freshservice.com')
        expect(post_message.send(:jwt_payload)).to include({
          product: "freshservice",
          product_account_id: @account.id,
          is_server: true,
          user_email: "sample@freshservice.com"
        })
      end
    end
  end
end
