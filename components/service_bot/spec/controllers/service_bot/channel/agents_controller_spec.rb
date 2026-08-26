# frozen_string_literal: true
require 'spec_helper'
module ServiceBot::Channel
  RSpec.describe AgentsController, type: :controller, v2_controller: true do
    routes { ServiceBot::Engine.routes }
    include ::ServiceBot::AuthHelper
    include ::ServiceBot::ServiceBotHelper
    include ::UsersTestHelper

    before do
      setup
      stub_private_api
      allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(true)
      @agents = 2.times.map { add_test_agent(@account) }
      @controller.request.env["HTTP_AUTHORIZATION"] = auth_token

    end
    def request_params
      { version: "_", format: :json }
    end
    it "agent list" do
      index_keys = ["agents"]
      user = agent_with_manage_ticket_privilege
      set_run_as_user(user.email)
      get(:index, controller_params)
      assert_response(200)
      expect(JSON.parse(response.body).keys).to be_truthy
      value_ids = JSON.parse(response.body)["agents"].map { |value| value["id"] }
      agent_ids = @account.agents_from_cache.paginate(per_page: 30, page: 1).collect do |i|
        i.user_id
      end
      expect(agent_ids).to(eq(value_ids))
    end
    it "agent show" do
      show_keys = ["agent"]
      user = agent_with_manage_ticket_privilege
      set_run_as_user(user.email)
      get(:show, construct_params(id: @agents.first.id))
      assert_response(200)
      expect(JSON.parse(response.body).keys).to be_truthy
    end

  end
end
