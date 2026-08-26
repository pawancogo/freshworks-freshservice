# frozen_string_literal: true
require 'spec_helper'

module Admin
  RSpec.describe AwsNativeAppDeprecationConfigurationsController, type: :controller, v2_controller: true do
    include JsonPattern
    include ControllerTestHelper
    include AwsNativeAppDeprecationConfigurationTestHelper

    before { setup }

    def setup
      super
      stub_private_api
      AwsNativeAppDeprecation.remove(Account.current.id)
    end

    after(:each) do
      AwsNativeAppDeprecation.remove(Account.current.id)
    end

    it 'should create with support_help_needed false with admin user' do
      login_admin
      create_deprecation_of_aws_native_app_data
      post :create, params: { support_help_needed: false }
      assert_response 202
      agent_assertions(@agent, 'false')
    end

    it 'should throw 400 for invalid value' do
      login_admin
      stub_private_api
      create_deprecation_of_aws_native_app_data
      invalid_value = Faker::Lorem.characters(number: 10)
      post :create, params: { support_help_needed: invalid_value }
      assert_response 400
      match_json([bad_request_error_pattern('support_help_needed', 'is not included in the list').stringify_keys])
    end

    it 'should create with any agent with support_help_needed true' do
      test_user = add_test_agent(@account, role: Role.find_by(name: 'IT Supervisor').id)
      login_as(test_user)
      stub_private_api
      create_deprecation_of_aws_native_app_data
      post :create, params: { support_help_needed: true }
      assert_response 202
      agent_assertions(test_user, true)
    end

    it 'should create with non-admin agent with support_help_needed false' do
      test_user = add_test_agent(@account, role: Role.find_by(name: 'IT Supervisor').id)
      login_as(test_user)
      stub_private_api
      create_deprecation_of_aws_native_app_data
      post :create, params: { support_help_needed: false }
      assert_response 202
      agent_assertions(test_user, false)
    end

    it 'should not create with occasional agent' do
      create_deprecation_of_aws_native_app_data
      test_user = add_test_agent(@account, occasional: true, role: Role.find_by(name: 'Account Admin').id)
      login_as(test_user)
      stub_private_api
      post :create, params:{ support_help_needed: true }
      assert_response 403
    end

    it 'should thorw access denied for non ci role agent in esm mode' do
      manage_user_role = create_role(name: Faker::Name.name, privilege_list: %w(view_contracts))
      @manage_ci_agent = add_test_agent(@account, role: manage_user_role.id)
      login_as(@manage_ci_agent)
      stub_private_api
      post :create, params: { support_help_needed: true}
      assert_response 403
    end

    it 'should create with a ci role agent in esm mode' do
      create_deprecation_of_aws_native_app_data
      allow_any_instance_of(User).to receive(:can_view_ci).and_return(true)
      manage_user_role = create_role(name: Faker::Name.name, privilege_list: %w(view_ci))
      @manage_ci_agent = add_test_agent(@account, role: manage_user_role.id)
      login_as(@manage_ci_agent)
      stub_private_api
      post :create, params: { support_help_needed: true}
      assert_response 202
      agent_assertions(@manage_ci_agent, true)
    end
  end
end
