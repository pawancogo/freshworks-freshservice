# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::Actions::Workspaces do

  describe '#call' do
    context 'when API request is successful' do
      context 'when user_email is passed in params' do
        it 'calls user_realm_url and returns user specific workspace list' do
          url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/ypages/v1/users/-/realms"
          allow(VirtualAgent::FreshconnectProxy).to receive(:new).with(
            hash_including(
              request_method: :get,
              url: url,
              handler_type: :freshconnect,
              params: {email:"kanimozhi.elumalai@freshworks.com"}
            )
          ).and_return(double('CreateDouble', call: double( body:{ 'data': {'items': [{'real': 'slack', 'realm_workspace_id': 'ABCD1234'}]}})))
          expect(ServiceBot::Actions::Workspaces.new(params: {user_email: 'kanimozhi.elumalai@freshworks.com'}).realm_workspace_ids).to eq([{'real' => 'slack', 'realm_workspace_id' => 'ABCD1234'}])
        end
      end
      context 'when user_email is not passed' do
        it 'calls account_realm_url and returns all the workspace list' do
          url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/ypages/v1/accounts/-/realms"
          allow(VirtualAgent::FreshconnectProxy).to receive(:new).with(
            hash_including(
              request_method: :get,
              url: url,
              handler_type: :freshconnect
            )
          ).and_return(double('CreateDouble', call: double( body:{ 'data': {'items': [{'real': 'slack', 'realm_workspace_id': 'ABCD1234'}]}})))
          expect(ServiceBot::Actions::Workspaces.new(params: {}).realm_workspace_ids).to eq([{'real' => 'slack', 'realm_workspace_id' => 'ABCD1234'}])
        end
      end
    end
    context 'when API request fails' do
      it 'returns an empty array' do
        url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/ypages/v1/accounts/-/realms"
        allow(VirtualAgent::FreshconnectProxy).to receive(:new).with(
          hash_including(
            request_method: :get,
            url: url,
            handler_type: :freshconnect
          )
        ).and_return(double('CreateDouble', call: double(body: {})))
        expect(ServiceBot::Actions::Workspaces.new(params: {}).realm_workspace_ids).to eq([])
      end
      it 'logs timeout error message when HTTP call raises a timeout and returns empty array' do
        url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/ypages/v1/accounts/-/realms"
        timeout_error = Net::OpenTimeout.new('execution expired')

        proxy_double = double('CreateDouble')
        allow(VirtualAgent::FreshconnectProxy).to receive(:new).with(
          hash_including(
            request_method: :get,
            url: url,
            handler_type: :freshconnect
          )
        ).and_return(proxy_double)

        allow(proxy_double).to receive(:call).and_raise(timeout_error)
        expect(Rails.logger).to receive(:error).with("Realm API request to #{url} failed: execution expired")
        expect(ServiceBot::Actions::Workspaces.new(params: {}).realm_workspace_ids).to eq([])
      end
    end
  end
end
