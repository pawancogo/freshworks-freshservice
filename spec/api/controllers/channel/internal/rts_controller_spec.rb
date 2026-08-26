# frozen_string_literal: true
require 'spec_helper'
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))
module Channel
  module Internal
    RSpec.describe RtsController, type: :controller, v2_controller: true do
      include JsonPattern
      include ChatbotSettingsHelper
      include Channel::Internal::AuthHelper
      before do
        setup
        stub_private_api
        @controller.request.env['HTTP_AUTHORIZATION'] = auth_token
      end

      describe '#rts' do
        before(:each) do
          Account.current.features.journeys.create unless Account.current.features_included?(:journeys)
        end

        it 'returns 403 when Jounrney feature is not present' do
          Account.current.features.journeys.destroy
          get(:rts, params: controller_params, as: :json)
          assert_response(403)
        end

        it 'return rts account_id and rts api key in response' do
          create_chatbot_setting unless @account.chatbot_setting
          expected_rts_keys = %w[rts_account_id rts_key]
          get(:rts, params: controller_params, as: :json)
          expect(response).to have_http_status(:ok)
          expect(parsed_response.keys).to match_array(expected_rts_keys)
        end
      end
    end
  end
end
