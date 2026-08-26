# frozen_string_literal: true

require 'spec_helper'
module Channel
  RSpec.describe ChannelAgentsController, type: :controller, v2_controller: true do
    before { setup }

    it 'returns agents matching the provided user_ids' do
      user = add_agent(@account)
      user_ids = [user.id]
      get :list_agents, params: { user_ids: user_ids.to_json }, format: :json

      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      parsed_response = JSON.parse(response.body)
      expect(parsed_response.first['email']).to eql(user.email)
    end

    describe '#force_jwt_auth_except_actions' do
      it 'returns only index as the excepted action' do
        expect(@controller.safe_send(:force_jwt_auth_except_actions)).to eq(%i[index])
      end
    end

    describe '#force_jwt_auth?' do
      before do
        allow(@controller).to receive(:channel_api_jwt_enforced?).and_return(true)
        allow(@controller).to receive(:channel_api?).and_return(true)
      end

      context 'when action is index' do
        it 'returns false (index is excepted from forced JWT)' do
          allow(@controller).to receive(:action_name).and_return('index')
          expect(@controller.safe_send(:force_jwt_auth?)).to be false
        end
      end

      context 'when action is list_agents' do
        it 'returns true (list_agents is not excepted from forced JWT)' do
          allow(@controller).to receive(:action_name).and_return('list_agents')
          expect(@controller.safe_send(:force_jwt_auth?)).to be true
        end
      end
    end
  end
end
