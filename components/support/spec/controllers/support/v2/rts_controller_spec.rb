# frozen_string_literal: true
require 'spec_helper'
require_relative '../../../../../../spec/support/routes_helper'

module Support
  module V2
    describe RtsController, type: :controller do
      include ChatbotSettingsHelper
      include JsonPattern
      include RoutesHelper
      before { setup }

      describe '#rts' do
        it 'should not get rts data without source or channel name' do
          get :index, params: controller_params(channel_name: 'fs_journey_request_bulk_initiate')[:params]
          assert_response(:bad_request)
          match_json([bad_request_error_pattern(:source, :missing_field)])
          get :index, params: controller_params(source: 'journeys')[:params]
          assert_response(:bad_request)
          match_json([bad_request_error_pattern(:channel_name, :blank)])
        end
        it 'should not get rts data wih invalid channel name' do
          get :index, params: controller_params({ source: 'journeys', channel_name: 'fs_ticket_listview_global,fs_ticket_listview_agent_1,fs_problem_listview_global,fs_ticket_listview_groups_1' }, false)[:params]
          assert_response(:bad_request)
          match_json([bad_request_error_pattern(:channel_name, nil, append_msg: 'invalid channel name', code: :invalid_value)])
        end

        it 'should return 404 if chatbot setting is missing' do
          allow_any_instance_of(Account).to receive(:chatbot_setting).and_return(nil)
          get :index, params: controller_params({ source: 'journeys', channel_name: 'fs_journey_request_bulk_initiate' }, false)[:params]
          assert_response(:not_found)
        end

        it 'should get rts data' do
          create_chatbot_setting unless @account.chatbot_setting
          channel_names = 'fs_journey_request_bulk_initiate,fs_journey_request_list_view'
          get :index, params: controller_params({ source: 'journeys', channel_name: channel_names }, false)[:params]
          assert_response(:ok)
          response = parse_response(@response.body).deep_symbolize_keys
          asset_validation_for_rts_payload(response, channel_names)
        end

        it 'should get 400 if invalid channel passed through journeys details' do
          channel_names = 'invalid_journey_channel'
          get :index, params: controller_params({ channel_name: channel_names, source: 'journeys' }, false)[:params]
          assert_response(:bad_request)
          match_json([bad_request_error_pattern(:channel_name, nil, append_msg: 'invalid channel name', code: :invalid_value)])
        end

        def wrap_cname(params)
          { rts: params }
        end

        it 'should return 404 if no chatbot setting is present' do
          stub_private_api
          allow_any_instance_of(Account).to receive(:chatbot_setting).and_return(nil)
          get :index, params: controller_params({ source: 'journeys', channel_name: 'fs_journey_request_bulk_initiate' })[:params]
          assert_response :not_found
        ensure
          stub_public_api
        end

        it 'should return 404 if no rts key is present in chatbot setting' do
          stub_private_api
          chatbot_setting = @account.chatbot_setting ? @account.chatbot_setting : create_chatbot_setting
          chatbot_setting.rts_key = nil
          allow_any_instance_of(Account).to receive(:chatbot_setting).and_return(chatbot_setting)
          get :index, params: controller_params({ source: 'journeys', channel_name: 'fs_journey_request_bulk_initiate' })[:params]
          assert_response :not_found
        ensure
          stub_public_api
          chatbot_setting.destroy if chatbot_setting
        end

        it 'should return 200 if chatbot setting is present and rts key is present' do
          stub_private_api
          create_chatbot_setting unless @account.chatbot_setting
          get :index, params: controller_params({ source: 'journeys', channel_name: 'fs_journey_request_bulk_initiate' })[:params]
          assert_response :ok
        ensure
          stub_public_api
        end
      end

      describe 'render_errors fallback' do
        controller do
          # expose public method for test
          def test_render_errors
            render_errors(nil)
          end
        end

        before do
          fake_routes do
            get 'test_render_errors' => 'support/v2/rts#test_render_errors'
          end
        end

        it 'logs error and renders 500 when error hash is empty' do
          create_chatbot_setting unless @account.chatbot_setting
          channel_names = 'fs_journey_request_bulk_initiate,fs_journey_request_list_view'
          get :test_render_errors, params: controller_params({ source: 'journeys', channel_name: channel_names }, false)[:params]

          expect(response.status).to eq(500)
        end
      end

      private

      def asset_validation_for_rts_payload(response, channel_names)
        assert_equal(@account.chatbot_setting.rts_account_id, response[:rts][:rts_account_id])
        assert_equal(RTS_CONFIG[:socket_url], response[:rts][:url])
        assert_equal(IrisNotificationsConfig['rtsUrl'], response[:rts][:cdn_url])
        assert_equal(String, response[:rts][:token].class)
        assert_equal(channel_names, docode_token(response).first['credentials'].map { |h| h['resource'] }.join(','))
      end

      def docode_token(response)
        JWT.decode(response[:rts][:token], @account.chatbot_setting.rts_key)
      end

      def invalid_channel_name
        'fs_change_updater_100, fs_change_list_global'
      end
    end
  end
end
