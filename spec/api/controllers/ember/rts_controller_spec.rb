# frozen_string_literal: true
require 'spec_helper'
module Ember
  RSpec.describe RtsController, type: :controller, v2_controller: true do
    include ChatbotSettingsHelper
    include JsonPattern
    before { setup }
    it "should not get rts data with invalid params" do
      get(:index, controller_params(test_source: "fs_alerts", channel_name: "fs_alerts"))
      assert_response(400)
      match_json([bad_request_error_pattern(:test_source, :invalid_field, message: "Unexpected/invalid field in request")])
      get(:index, controller_params(source: "fs_alerts", test_channel_name: "alert,ticket"))
      assert_response(400)
      match_json([bad_request_error_pattern(:test_channel_name, :invalid_field, message: "Unexpected/invalid field in request")])
      get(:index, controller_params(source: "fs_alert", channel_name: "fs_alerts"))
      assert_response(400)
      match_json([bad_request_error_pattern(:source, "invalid source", code: :invalid_value)])
    end
    it "should not get rts data without source or channel name" do
      get(:index, controller_params(channel_name: "fs_alerts"))
      assert_response(400)
      match_json([bad_request_error_pattern(:source, :missing_field)])
      get(:index, controller_params(source: "fs_alerts"))
      assert_response(400)
      match_json([bad_request_error_pattern(:channel_name, :blank)])
    end
    it "should not get rts data wih invalid channel name" do
      get(:index, controller_params({ source: "fs_alerts", channel_name: "fs_ticket_listview_global,fs_ticket_listview_agent_1,fs_problem_listview_global,fs_ticket_listview_groups_1" }, false))
      assert_response(400)
      match_json([bad_request_error_pattern(:channel_name, nil, append_msg: "invalid channel name", code: :invalid_value)])
    end
    it "should return 404 if chatbot setting is missing" do
      begin
        (allow_any_instance_of(Account).to receive(:chatbot_setting).and_return(nil)
        get(:index, controller_params({ source: "fs_alerts", channel_name: "fs_alerts" }, false))
        assert_response(404))
      ensure

      end
    end
    it "should get rts data" do
      create_chatbot_setting unless @account.chatbot_setting
      channel_names = "fs_ticket_listview_global,fs_ticket_listview_agent,fs_ticket_listview_groups,fs_ticket_listview_agent_1,fs_ticket_listview_agent_2,fs_ticket_listview_groups_3,fs_ticket_listview_groups_4,fs_ticket_listview_groups_5"
      get(:index, controller_params({ source: "ticket_list", channel_name: channel_names }, false))
      assert_response(200)
      response = parse_response(@response.body).deep_symbolize_keys
      asset_validation_for_rts_payload(response, channel_names)
    end
    it "should get 400 if invalid channel passed through ticket details" do
      channel_names = "/hodor-ember3.freshservice-dev.com/collidfsion/32/view, /hodor-ember3.freshservice-dev.com/collis/ion/32/view.notify"
      get(:index, controller_params({ channel_name: channel_names, source: "ticket_details" }, false))
      assert_response(400)
      match_json([bad_request_error_pattern(:channel_name, nil, append_msg: "invalid channel name", code: :invalid_value)])
    end
    it "return rts data details page" do
      create_chatbot_setting unless @account.chatbot_setting
      channel_names = "/hodor-ember3.freshservice-dev.com/collision/32/view, /hodor-ember3.freshservice-dev.com/collision/32/view.notify, /hodor-ember3.freshservice-dev.com/collision/32/reply.notify, /hodor-ember3.freshservice-dev.com/collision/32/reply, fs_ticket_update_32"
      get(:index, controller_params({ channel_name: channel_names, source: "ticket_details" }, false))
      assert_response(200)
      response = parse_response(@response.body).deep_symbolize_keys
      asset_validation_for_rts_payload(response, channel_names)
    end

    def wrap_cname(params)
      { rts: params }
    end

    it 'should return 404 if no chatbot setting is present' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:chatbot_setting).and_return(nil)
      get :index, params: controller_params({ source: 'ticket_details', channel_name: 'fs_ticket_update_1' })[:params]
      assert_response 404
    ensure
      stub_public_api
    end

    it 'should return 404 if no rts key is present in chatbot setting' do
      stub_private_api
      chatbot_setting = @account.chatbot_setting ? @account.chatbot_setting : create_chatbot_setting
      chatbot_setting.rts_key = nil
      allow_any_instance_of(Account).to receive(:chatbot_setting).and_return(chatbot_setting)
      get :index, params: controller_params({ source: 'ticket_details', channel_name: 'fs_ticket_update_1' })[:params]
      assert_response 404
    ensure
      stub_public_api
      chatbot_setting.destroy if chatbot_setting
    end

    it 'should return 200 if chatbot setting is present and rts key is present' do
      stub_private_api
      create_chatbot_setting unless @account.chatbot_setting
      get :index, params: controller_params({ source: 'ticket_details', channel_name: 'fs_ticket_update_1' })[:params]
      assert_response 200
    ensure
      stub_public_api
    end

    context 'when account mode is MSP', account_mode: :msp do
      before do
        stub_private_api
      end

      let!(:chatbot_setting) { @account.chatbot_setting || create_chatbot_setting }

      context 'when chatbot setting is present' do
        context 'when rts key is present' do
          it 'should return 200' do
            get :index, params: controller_params({ source: 'ticket_details', channel_name: 'fs_ticket_update_1' })[:params]
            expect(response).to have_http_status(:ok)
          end
        end
      end
    end

    %w(ticket change).each do |mod|
      before(:each) do
        stub_private_api
        @account.chatbot_setting.destroy if @account.chatbot_setting
        create_chatbot_setting
      end

      it "should get RTS data for #{mod} details page" do
        channel_names = (mod == 'ticket'.freeze) ? 'fs_ticket_update_1'.freeze : 'fs_change_update_1'.freeze
        get :index, params: controller_params({ source: "#{mod}_details", channel_name: channel_names })[:params]
        assert_response 200
        response = parse_response(@response.body).deep_symbolize_keys
        asset_validation_for_rts_payload(response, channel_names)
      end

      it "should fail to fetch RTS data for #{mod} details page" do
        channel_names = (mod == 'ticket'.freeze) ? 'fs_tkt_update_1'.freeze : 'fs_chg_update_1'.freeze
        get :index, params: controller_params({ source: "#{mod}_details", channel_name: channel_names })[:params]
        assert_response 400
      end

      it "should get RTS data for new #{mod} page" do
        get :index, params: controller_params({ source: "#{mod}_details", channel_name: '*' })[:params]
        assert_response 200
        response = parse_response(@response.body).deep_symbolize_keys
        asset_validation_for_rts_payload(response, '*')
      end

      it "should fail to fetch RTS data for new #{mod} page with invalid channels" do
        get :index, params: controller_params({ source: "#{mod}_details", channel_name: invalid_channel_name })[:params]
        assert_response 400
      end

      it "should get RTS data for #{mod} list page with valid channels" do
        channel_names = (mod == 'ticket'.freeze) ? 'fs_ticket_listview_global'.freeze : 'fs_change_list_global'.freeze
        get :index, params: controller_params({ source: "#{mod}_list", channel_name: channel_names })[:params]
        response = parse_response(@response.body).deep_symbolize_keys
        asset_validation_for_rts_payload(response, channel_names)
      end

      it "should get RTS data for #{mod} list page with valid ws channels" do
        channel_names = (mod == 'ticket'.freeze) ? 'fs_ticket_listview_workspace_1'.freeze : 'fs_change_list_ws_1'.freeze
        get :index, params: controller_params({ source: "#{mod}_list", channel_name: channel_names })[:params]
        response = parse_response(@response.body).deep_symbolize_keys
        asset_validation_for_rts_payload(response, channel_names)
      end

      it "should fail to fetch RTS data for #{mod} list page with invalid channels" do
        create_chatbot_setting unless @account.chatbot_setting
        get :index, params: controller_params({ source: "#{mod}_list", channel_name: invalid_channel_name })[:params]
        assert_response 400
      end

      after(:each) do
        stub_public_api
      end
    end

    private

    def asset_validation_for_rts_payload(response, channel_names)
      assert_equal(@account.chatbot_setting.rts_account_id, response[:rts][:rts_account_id])
      assert_equal(RTS_CONFIG[:socket_url], response[:rts][:url])
      assert_equal(IrisNotificationsConfig["rtsUrl"], response[:rts][:cdn_url])
      assert_equal(String, response[:rts][:token].class)
      assert_equal(channel_names, docode_token(response).first["credentials"].map { |h| h["resource"] }.join(","))
    end

    def docode_token(response)
      JWT.decode(response[:rts][:token], @account.chatbot_setting.rts_key)
    end

    def invalid_channel_name
      'fs_change_updater_100, fs_change_list_global'
    end
  end
end
