# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::Actions::CreateWhitelistGroups do

  def expected_payload
    {
      "api_version": "1.0",
      "data": {
          "items": [
              {
                  "id": "1",
                  "realm_channel_id": "C05HR2SDAGJ",
                  "realm_channel_name": "random",
                  "type": "PUBLIC",
                  "is_whitelist": true,
                  "group_parent_id": "324514"
              },
              {
                  "id": "2",
                  "realm_channel_id": "C05HR2SDAGK",
                  "realm_channel_name": "group2",
                  "type": "PRIVATE",
                  "is_whitelist": true,
                  "group_parent_id": "32146375226"
              }
          ]
      }
    }
  end

  describe '#call' do
    let(:url) { "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/groups/-/whitelist" }
    let(:params) { { group_ids: [1, 2], realm: 'test_realm', workspace_id: 'workspace_123' } }
    let(:jwt_token) { JWT.encode({ product: 'freshservice', product_account_id: Account.current.id.to_s, exp: 1.hour.from_now.to_i, is_server: true }, SERVICE_BOT_CONFIG[:freshconnect][:jwt_secret]) }

    context 'when API request is successful' do
      it 'calls the create API with correct headers and payload' do
        allow(VirtualAgent::FreshconnectProxy).to receive(:new).with(
          hash_including(
            request_method: :post,
            url: url,
            handler_type: :freshconnect,
            body: { realm: 'test_realm', group_ids: [1, 2], realm_workspace_id: 'workspace_123' },
            headers: {
              'AUTHORIZATION' => jwt_token,
              'Content-Type' => 'application/json'
            }
          )
        ).and_return(double('CreateDouble', call: double(body: expected_payload)))

        expect(ServiceBot::Actions::CreateWhitelistGroups.new(params).call.body).to eq(expected_payload)
      end
    end
  end
end
