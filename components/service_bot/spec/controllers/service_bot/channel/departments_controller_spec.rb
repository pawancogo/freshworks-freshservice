# frozen_string_literal: true
require 'spec_helper'
module ServiceBot::Channel
  RSpec.describe DepartmentsController, type: :controller, v2_controller: true do
    routes { ServiceBot::Engine.routes }
    include JsonPattern
    include ::ServiceBot::AuthHelper
    include ::ServiceBot::ServiceBotHelper
    before do
      setup
      stub_private_api
      @controller.request.env["HTTP_AUTHORIZATION"] = auth_token
    end
    def request_params
      { version: "_", format: :json }
    end

    it "department list" do
      index_keys = %w[domain departments]
      user = agent_with_view_department_privilege
      set_run_as_user(user.email)
      get(:index, controller_params)
      assert_response(200)
      expect(index_keys).to(eq(JSON.parse(response.body).keys))
      value_ids = JSON.parse(response.body)["departments"].map { |value| value["id"] }
      department_ids = user.account.departments.ids
      expect(department_ids).to(eq(value_ids))
    end
    it "department list deactivated user" do
      set_run_as_user(deactivated_user.email)
      get(:index, controller_params)
      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    end
    it "department list requester user scope" do
      allow_any_instance_of(DepartmentsController).to receive(:check_user_workspace).and_return(true)
      index_keys = %w[domain departments]
      user = user_requester_scope
      Account.current.features.virtual_agent.create
      set_run_as_user(user.email)
      get(:index, controller_params)
      Account.current.features.virtual_agent.destroy
      assert_response(200)
      expect(index_keys).to(eq(JSON.parse(response.body).keys))
      value_ids = JSON.parse(response.body)["departments"].map { |value| value["id"] }
      department_ids = user.departments.ids
      expect(department_ids).to(eq(value_ids))
    end
  end
end
