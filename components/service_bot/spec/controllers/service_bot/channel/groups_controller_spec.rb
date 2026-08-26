# frozen_string_literal: true
require 'spec_helper'
module ServiceBot::Channel
  RSpec.describe GroupsController, type: :controller, v2_controller: true do
    routes { ServiceBot::Engine.routes }
    include JsonPattern
    include ::ServiceBot::AuthHelper
    include ::ServiceBot::ServiceBotHelper
    include UsersTestHelper

    let(:params) do
      {
        'service_bot_group' => {
          'payload' => {
            'item' => { 'context_id' => 9, 'realm_channel_name' => 'general', 'realm' => 'some_realm' },
            'actor' => { 'email' => 'andrea@freshservice.com' },
          },
          'payload_type' => 'conversation_create'
        }
      }
    end

    before do
      setup
      stub_private_api
      @controller.request.env["HTTP_AUTHORIZATION"] = auth_token
    end
    def request_params
      { version: "_", format: :json }
    end

    it "group list" do
      agent = add_test_agent(@account)
      set_run_as_user(agent.email)
      get(:index, controller_params(per_page: 30, page: 1))
      assert_response(:ok)
      match_json(GroupBlueprint.render_as_hash(@account.groups.paginate(per_page: 30, page: 1), view: :service_bot, root: :groups).merge(domain: Account.current.main_portal.host))
    end
    it "agent show" do
      agent = add_test_agent(@account)
      set_run_as_user(agent.email)
      get(:show, construct_params(id: @account.groups.first.id))
      assert_response(:ok)
      match_json(GroupBlueprint.render_as_hash(@account.groups.first, view: :service_bot, root: :group).merge(domain: Account.current.main_portal.host))
    end
    it 'channel_association renders the correct response' do
      allow(controller).to receive(:current_account).and_return(@account)
      allow(controller).to receive(:render).and_return(true)
      post :channel_association, params: params
      assert_response(204)
    end
    it 'channel_association renders the correct response when actor is nil' do
      allow(controller).to receive(:current_account).and_return(@account)
      allow(controller).to receive(:render).and_return(true)
      params['service_bot_group']['payload']['actor']['email'] = nil
      post :channel_association, params: params
      assert_response(204)
    end
  end
end
