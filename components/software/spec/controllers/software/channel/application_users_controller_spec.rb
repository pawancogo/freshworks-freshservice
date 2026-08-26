require_relative '../../../spec_helper'

module Software::Channel
  RSpec.describe ApplicationUsersController, type: :controller, v2_controller: true do
    routes { Software::Engine.routes }
    include(ResponseFormatHelper)
    include(Software::ApplicationsTestHelper)
    include(Software::ApplicationUsersTestHelper)
    include(Contract::ContractsTestHelper)
    include(JsonPattern)
    before do
      setup
      common_setup
    end
    def common_setup
      @account.features.saas_app_management.create
      Cmdb::ApplicationUser.destroy_all
      stub_public_api
    end
    it("create for single user without saas app management feature") do
      stub_private_api
      @account.features.saas_app_management.destroy
      user = add_new_user(@account)
      app = create_application(:status_id => 3)
      params = construct_params(:application_id => app.id, :application_users => ([{ :user_id => user.id, :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]) }]), :version => "private")
      post(:create, params)
      assert_response(403)
    end
    it("create for single user successfully") do
      stub_private_api
      user = add_new_user(@account)
      app = create_application(:status_id => 3)
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_id => user.id, :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]) }])))
      assert_response(201)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0], app_users_success_pattern(app.id, app.application_users.find_by(:user_id => user.id).id, true))
    end
    it("create by passing latest date value for first used field") do
      stub_private_api
      app = create_application(:status_id => 3)
      user = add_new_user(@account)
      app_user = create_app_user(:application => app, :user => user, :first_used => Date.yesterday)
      first_used = app_user.first_used
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_id => user.id, :first_used => Date.today.iso8601, :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]) }])))
      assert_response(200)
      app_user.reload
      expect(app_user.first_used).to(eq(first_used))
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0], app_users_success_pattern(app.id, app.application_users.find_by(:user_id => user.id).id, true))
    end
    it("create by passing earlier date value for last used field") do
      stub_private_api
      app = create_application(:status_id => 3)
      user = add_new_user(@account)
      app_user = create_app_user(:application => app, :user => user, :last_used => Date.today)
      last_used = app_user.last_used
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_id => user.id, :last_used => Date.yesterday.iso8601, :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]) }])))
      assert_response(200)
      app_user.reload
      expect(app_user.last_used).to(eq(last_used))
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0], app_users_success_pattern(app.id, app.application_users.find_by(:user_id => user.id).id, true))
    end
    it("destroy with empty params") do
      stub_private_api
      app = create_application(:status_id => 3)
      delete(:destroy, controller_params(:application_id => app.id))
      assert_response(400)
      match_json([bad_request_error_pattern("user_emails", :missing_field), bad_request_error_pattern("source", :missing_field)])
    end
    it("destroy with invalid email id") do
      stub_private_api
      invalid_email = "invalid@gmail.com"
      app = create_application(:status_id => 3)
      delete(:destroy, controller_params(:application_id => app.id, :user_emails => invalid_email, :source => "okta"))
      assert_response(404)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response[0]["error"], bad_request_error_pattern_with_additional_fields("user_emails", nil, "There is no record matching the id: #{invalid_email}", :http_code => 404, :code => :invalid_id))
    end
    it("destroy with source mismatch") do
      stub_private_api
      app = create_application(:status_id => 3)
      user = add_new_user(@account)
      app_user = create_app_user(:application => app, :user => user)
      source = create_source("okta_#{Time.now.to_i}")
      app_user_source = add_source_to_app_user(:app_user => app_user, :source => source)
      delete(:destroy, controller_params(:application_id => app.id, :user_emails => user.email, :source => "azure"))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response[0]["error"][0], bad_request_error_pattern_with_additional_fields("source", nil, "is invalid", :http_code => 400))
    end
    it("destroy with single and multi source") do
      stub_private_api
      app = create_application(:status_id => 3)
      user_arr = []
      app_user_arr = []
      source = create_source("okta_#{Time.now.to_i}")
      2.times do |i|
        (user_arr << add_new_user(@account))
        (app_user_arr << create_app_user(:application => app, :user => user_arr[i]))
        add_source_to_app_user(:app_user => app_user_arr[i], :source => source)
      end
      add_source_to_app_user(:app_user => app_user_arr[0])
      delete(:destroy, controller_params(:application_id => app.id, :user_emails => ("#{user_arr[0].email},#{user_arr[1].email}"), :source => source.value))
      assert_response(204)
      expect(false).to(eq(app.application_users.find_by(:user_id => user_arr[0].id).source_names.include?(source.value)))
      expect(app.application_users.find_by(:user_id => user_arr[1].id)).to(be_nil)
    end
    it("create with valid additional data") do
      stub_private_api
      app = create_application(:status_id => 3)
      user = add_new_user(@account)
      app_user = create_app_user(:application => app, :user => user, :last_used => Date.today)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 2 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :additional_data => ({ :usage => ([{ :key => "Signed in applications", :value => (["OneDrive", "Outlook", "SharePoint"]) }]), :last_sync_date => "2019-10-10T00:00:00Z" }), :user_id => user.id, :license_id => license.display_id, :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]) }])))
      assert_response(200)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0], app_users_success_pattern(app.id, app.application_users.find_by(:user_id => user.id).id, true))
    end
    after do
      Cmdb::Application.destroy_all
      Cmdb::ApplicationUser.destroy_all
      @account.features.saas_app_management.create
    end
  end
end
