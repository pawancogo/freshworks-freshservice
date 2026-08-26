# frozen_string_literal: true
require 'spec_helper'
module ServiceBot::Channel
  RSpec.describe UsersController, type: :controller, v2_controller: true do
    routes { ServiceBot::Engine.routes }
    include JsonPattern
    include ::ServiceBot::AuthHelper
    include ::ServiceBot::ServiceBotHelper
    before do
      setup
      stub_private_api
      @requester = add_new_user(@account)
      @agent = add_test_agent(@account)
      @deactivated_user = deactivated_user
      @controller.request.env["HTTP_AUTHORIZATION"] = auth_token
      @account.features.virtual_agent.create
    end
    def request_params
      { version: "_", format: :json }
    end
    it "me requester" do
      set_run_as_user(@requester.email)
      get(:me, construct_params(email: @requester.email))
      match_json({ domain: Account.current.host }.merge!(UserBlueprint.render_as_hash(@requester, view: :me)))
      assert_response(:ok)
    end
    it "me deactivated user" do
      set_run_as_user(@deactivated_user.email)
      get(:me, construct_params(email: @deactivated_user.email))
      assert_response(:forbidden)
    end
    it "me agent" do
      set_run_as_user(@agent.email)
      get(:me, construct_params(email: @agent.email))
      match_json({ domain: Account.current.host }.merge!(UserBlueprint.render_as_hash(@agent, view: :me)))
      assert_response(:ok)
    end

    it "test_allowed_features_with_feature_enabled" do
      actual = @controller.send(:allowed_features)
      assert_equal [:virtual_agent, :fr_project], actual
    end

  end
end
