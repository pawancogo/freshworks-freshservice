# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::Actions::DeleteWhitelistGroups do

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
                  "is_whitelist": false,
                  "group_parent_id": "324514"
              }
          ]
      }
    }
  end

  describe '#call' do
    context 'when API request is successful' do
      it 'calls the delete API and returns the response' do
        url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/groups/-/whitelist"
        params = { group_ids: [ 2, 3], realm: 'slack', workspace_id: 'workspace_123' }
        allow(VirtualAgent::FreshconnectProxy).to receive(:new).with(
          hash_including(
            request_method: :delete,
            url: url,
            handler_type: :freshconnect,
            body: { realm: 'slack', group_ids: [ 2, 3], realm_workspace_id: 'workspace_123' }
          )
        ).and_return(double('CreateDouble', call: double( body: expected_payload)))
        expect(ServiceBot::Actions::DeleteWhitelistGroups.new(params).call.body).to eq(expected_payload)
      end
    end
  end
end
