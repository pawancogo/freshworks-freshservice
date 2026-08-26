# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Actions::ChannelUser do
  def channel_user_body
    {
      "api_version": "1.0",
      "data": {
          "item": {
              "id": "4007261159",
              "email": "sample@freshservice.com",
              "realms": {
                  "freshservice": {
                      "first_name": "Gnanasuriyan",
                      "last_name": "Gnanaoli",
                      "status": "0",
                      "role": "0",
                      "deleted": false,
                      "fw_user_id": "544133745145592607"
                  },
                  "slack": {
                      "first_name": "gnanasuriyan.gnanaoli",
                      "profile_image_url": "https://secure.gravatar.com/avatar/2f49d5660849fee41d704729ea1792f0.jpg?s=48&d=https%3A%2F%2Fa.slack-edge.com%2Fdf10d%2Fimg%2Favatars%2Fava_0010-48.png",
                      "status": "1",
                      "role": "2",
                      "deleted": false,
                      "realm_user_id": "U02DJ9N4AVC",
                      "version": "1"
                  }
              }
          }
      }
    }.with_indifferent_access
  end

  describe '#realms' do
    context 'when realms are present' do
      it 'returns the realms' do
        params = { user_email: 'sample@freshservice.com' }
        url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/ypages/v1/users/-"
        channel_user_response = double('ChannelUserResponse', body: channel_user_body)
        allow(VirtualAgent::FreshconnectProxy).to receive(:new).with(
          hash_including(
            request_method: :get,
            url: url,
            handler_type: :freshconnect
          )
        ).and_return(double('ChannelUserApi', call: channel_user_response))
        expect(ServiceBot::Actions::ChannelUser.new(params: params).realms).to eq(channel_user_body.dig(:data, :item, :realms))
      end
    end
    context 'when no realms are present' do
      it 'returns the realms' do
        params = { user_email: 'sample@freshservice.com' }
        url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/ypages/v1/users/-"
        channel_user_response = double('ChannelUserResponse', body: {})
        allow(VirtualAgent::FreshconnectProxy).to receive(:new).with(
          hash_including(
            request_method: :get,
            url: url,
            handler_type: :freshconnect
          )
        ).and_return(double('ChannelUserApi', call: channel_user_response))
        expect(ServiceBot::Actions::ChannelUser.new(params: params).realms).to eq(nil)
      end
    end
  end
end
