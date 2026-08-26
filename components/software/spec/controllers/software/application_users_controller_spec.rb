require_relative '../../spec_helper'
require(Rails.root.join('spec/support/users_helper.rb'))
module Software
  RSpec.describe ApplicationUsersController, type: :controller, v2_controller: true do
    routes { Software::Engine.routes }
    include(ResponseFormatHelper)
    include(Software::ApplicationsTestHelper)
    include(Software::ApplicationUsersTestHelper)
    include(Contract::ContractsTestHelper)
    include(JsonPattern)
    include(UsersHelper)
    include(DepartmentsTestHelper)
    before do
      setup
      common_setup
    end
    def common_setup
      stub_public_api
      unless @account.features_included?(:saas_app_management) then
        @account.features.saas_app_management.create
      end
      test_role = create_role(privilege_list: %w[view_alerts])
      ws_info = {
        workspace_info: [
          { workspace_id: Workspace.primary_workspace.display_id, observer_of: [], roles: [{ role_id: test_role.id }] }
        ]
      }
      @user = add_test_esm_agent(@account, ws_info)
    end
    it("index without app users") do
      app = create_application
      get(:index, controller_params(:application_id => app.id))
      assert_response(200)
      match_json(app_users_index_pattern(app, []))
    end
    it("index with app users") do
      app = create_application
      app_user_array = []
      10.times { (app_user_array << create_app_user(:application => app)) }
      get(:index, controller_params(:application_id => app.id))
      assert_response(200)
      match_json(app_users_index_pattern(app, app_user_array))
    end
    it("index with invalid app id") do
      get(:index, controller_params(:application_id => -1))
      assert_response(404)
    end
    it("index with link header") do
      app = create_application
      app_user_array = []
      10.times { (app_user_array << create_app_user(:application => app)) }
      per_page = 9
      get(:index, controller_params(:application_id => app.id, :per_page => per_page))
      assert_response(200)
      expect((JSON.parse(response.body)["application_users"].count == per_page)).to(be_truthy)
      expect(response.headers["Link"]).to(eq("<http://#{@request.host}/api/v2/applications/#{app.id}/users?per_page=#{per_page}&page=2>; rel=\"next\""))
      get(:index, controller_params(:application_id => app.id, :per_page => per_page, :page => 2))
      assert_response(200)
      expect((JSON.parse(response.body)["application_users"].count == 1)).to(be_truthy)
      expect(response.headers["Link"]).to(be_nil)
    end
    it("index for an user usage configured app") do
      stub_private_api
      ref_software = Directory::Software.find_by(:name => "Microsoft Teams")
      app = create_application(:name => "Microsoft Teams", :directory_ref_id => (ref_software&.id))
      src = create_app_source("microsoft 365")
      app.sources = [src]
      app.save
      app_user_array = []
      2.times do
        (app_user_array << create_app_user(:application => app, :additional_data => ({ :usage => ([{ :key => "Team Messages", :metric => "Num", :value => 20 }, { :key => "Private Messages", :metric => "Num", :value => 3 }, { :key => "Calls", :value => 15, :metric => "calls" }, { :key => "Meetings", :value => 34, :metric => "meetings" }, { :key => "Report Period", :value => 10, :metric => "days" }]), :last_sync_date => "2019-10-10T00:00:00Z" })))
      end
      get(:index, controller_params(:application_id => app.id))
      assert_response(200)
      parsed_response = parse_response(response.body)
      if app.user_usage_columns_fixed? then
        expect(parsed_response["meta"]["usage_columns"]).to_not(be_nil)
      end
      match_json(app_users_index_pattern(app, app_user_array, response.headers["X-Total-Count"], true))
    end
    it("index for an user usage configured m365 app license type") do
      MemoizeUntil.clear_now_for(:day, :di_software_name_vs_ref_id)
      stub_private_api
      ref_software = Directory::Software.find_or_create_by(:name => "microsoft 365")
      app = create_application(:name => "microsoft 365", :directory_ref_id => (ref_software&.id))
      src = create_app_source("microsoft 365")
      app.sources = [src]
      app.save
      app_user_array = []
      2.times do
        (app_user_array << create_app_user(:application => app, :additional_data => ({ :usage => ([{ :key => "Product Type", :metric => "", :value => "Cloud" }, { :key => "Device Activations", :metric => "Num", :value => 3 }, { :key => "Last Activated Date", :value => 15, :metric => "" }, { :key => "License Type", :value => (["'License1',", "'License2'"]), :metric => "" }]), :last_sync_date => "2019-10-10T00:00:00Z" })))
      end
      get(:index, controller_params(:application_id => app.id))
      assert_response(200)
      parsed_response = parse_response(response.body)
      refute_includes(parsed_response['meta']['usage_columns']['license_type'], 'license_type')
    end
    it("index for usage columns without deprecated integration fields m365") do
      MemoizeUntil.clear_now_for(:day, :di_software_name_vs_ref_id)
      stub_private_api
      ref_software = Directory::Software.find_or_create_by(:name => "microsoft 365")
      app = create_application(:name => "microsoft 365", :directory_ref_id => (ref_software&.id))
      src = create_app_source("microsoft 365")
      app.sources = [src]
      app.save
      get(:index, controller_params(:application_id => app.id))
      assert_response(200)
      parsed_response = parse_response(response.body)
      refute_includes(parsed_response['meta']['usage_columns'], 'product_type')
    end
    it("index for meta if app is m365") do
      MemoizeUntil.clear_now_for(:day, :di_software_name_vs_ref_id)
      stub_private_api
      ref_software = Directory::Software.find_or_create_by(:name => "microsoft 365")
      app = create_application(:name => "microsoft 365", :directory_ref_id => (ref_software&.id))
      src = create_app_source("microsoft 365")
      app.graph_data = [{ :name => "MICROSOFT_E1", :type => "line", :data => ([3, 1]), :metric => "Licenses Consumed", :description => nil }.with_indifferent_access, { :name => "MICROSOFT_E2", :type => "line", :data => ([3, 1]), :metric => "Licenses Consumed", :description => nil }.with_indifferent_access]
      app.sources = [src]
      app.save
      source_hash = Cmdb::ApplicationUserSource.all.pluck(:choice_id, :name).to_h
      get(:index, controller_params(:application_id => app.id))
      assert_response(200)
      parsed_response = parse_response(response.body)
      expect(%W[MICROSOFT_E1 MICROSOFT_E2]).to(eq(parsed_response['meta']['usage_columns']['license_type']['choices']))
      expect(source_hash).to(eq(parsed_response["meta"]["source_list"]))
    end
    it("index for meta if app is not m365") do
      stub_private_api
      ref_software = Directory::Software.find_or_create_by(:name => "slack")
      app = create_application(:name => "slack", :directory_ref_id => (ref_software&.id))
      src = create_app_source("slack")
      app.sources = [src]
      app.save
      source_hash = Cmdb::ApplicationUserSource.all.pluck(:choice_id, :name).to_h
      app_user_array = []
      2.times do
        (app_user_array << create_app_user(:application => app, :additional_data => ({ :usage => ([{ :key => "Product Type", :metric => "", :value => "Cloud" }, { :key => "Device Activations", :metric => "Num", :value => 3 }, { :key => "Last Activated Date", :value => 15, :metric => "" }]), :last_sync_date => "2019-10-10T00:00:00Z" })))
      end
      get(:index, controller_params(:application_id => app.id))
      assert_response(200)
      parsed_response = parse_response(response.body)
      expect(source_hash).to(eq(parsed_response["meta"]["source_list"]))
      expect(parsed_response['meta'].keys).not_to include('license_types')
    end
    it("index for an app with ref id and without specified source") do
      stub_private_api
      ref_software = Directory::Software.find_by(:name => "Microsoft Teams")
      app = create_application(:name => "Microsoft Teams", :directory_ref_id => (ref_software&.id))
      app_user_array = []
      2.times do
        (app_user_array << create_app_user(:application => app, :additional_data => ({ :usage => ([{ :key => "Team Messages", :metric => "Num", :value => 20 }, { :key => "Private Messages", :metric => "Num", :value => 3 }, { :key => "Calls", :value => 15, :metric => "calls" }, { :key => "Meetings", :value => 34, :metric => "meetings" }, { :key => "Report Period", :value => 10, :metric => "days" }]), :last_sync_date => "2019-10-10T00:00:00Z" })))
      end
      get(:index, controller_params(:application_id => app.id))
      assert_response(200)
      parsed_response = parse_response(response.body)
      expect(parsed_response["meta"]["usage_columns"]).to(be_nil)
      match_json(app_users_index_pattern(app, app_user_array, response.headers["X-Total-Count"], true))
    end
    it("index for an user usage configured app and app name in downcase") do
      stub_private_api
      ref_software = Directory::Software.find_by(:name => "Microsoft Yammer")
      app = create_application(:name => "microsoft yammer", :directory_ref_id => (ref_software&.id))
      src = create_app_source("microsoft 365")
      app.sources = [src]
      app.save
      app_user_array = []
      2.times do
        (app_user_array << create_app_user(:application => app, :additional_data => ({ :usage => ([{ :key => "posts", :value => 15 }, { :key => "posts read", :value => 10 }, { :key => "posts liked", :value => 12 }, { :key => "Report Period", :value => 10 }]) })))
      end
      get(:index, controller_params(:application_id => app.id))
      assert_response(200)
      match_json(app_users_index_pattern(app, app_user_array, response.headers["X-Total-Count"], true))
    end
    it("index for an user usage configured app and app name with inst id") do
      stub_private_api
      ref_software = Directory::Software.find_by(:name => "Microsoft Yammer")
      app_name = "microsoft Yammer"
      inst_id = "aaa.com"
      app = create_application(:name => ((app_name + "-") + inst_id), :instance_identifier => inst_id, :directory_ref_id => (ref_software&.id))
      src = create_app_source("microsoft 365")
      app.sources = [src]
      app.save
      app_user_array = []
      2.times do
        (app_user_array << create_app_user(:application => app, :additional_data => ({ :usage => ([{ :key => "Sent Mails", :value => 15 }, { :key => "Received Mails", :value => 10 }, { :key => "Read Mails", :value => 12 }, { :key => "Report Period", :value => 10 }]) })))
      end
      get(:index, controller_params(:application_id => app.id))
      assert_response(200)
      match_json(app_users_index_pattern(app, app_user_array, response.headers["X-Total-Count"], true))
    end
    Software::ApplicationUserConstants::APP_USERS_ORDER_BY.each do |order_by_field|
      define_method("test_index_for_sort_by_#{order_by_field}") do
        app = create_application
        app_user_array = []
        5.times { create_app_user(:application => app) }
        params_hash = { :application_id => app.id, :order_by => ("#{order_by_field}"), :order_type => "asc" }
        app_user_array = Cmdb::ApplicationUser.where(:application_id => app.id).order("#{params_hash[:order_by]} #{params_hash[:order_type]}")
        get(:index, controller_params(params_hash))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = app_users_index_pattern(app, app_user_array)
        expect(actual_response).to(eq(expected_response))
      end
    end
    it("index for active user view private") do
      stub_private_api
      app = create_application
      app_user_array = []
      5.times { |t| (app_user_array << create_active_user(:application => app)) }
      get(:index, controller_params(:application_id => app.id, :view_name => "active"))
      assert_response(200)
      expect(5).to(eq(JSON.parse(response.body)["application_users"].count))
      match_json(app_users_index_pattern(app, app_user_array, response.headers["X-Total-Count"], true))
    end
    it("index for low usage view private") do
      stub_private_api
      app = create_application
      app_user_array = []
      2.times do |t|
        (app_user_array << create_low_usage_user(:application => app))
      end
      2.times { |t| (app_user_array << create_active_user(:application => app)) }
      (app_user_array << create_no_usage_user(:application => app))
      get(:index, controller_params(:application_id => app.id, :view_name => "low_usage"))
      assert_response(200)
      expect(2).to(eq(JSON.parse(response.body)["application_users"].count))
      match_json(app_users_index_pattern(app, app_user_array[(0..1)], response.headers["X-Total-Count"], true))
    end
    it("index for no usage view private") do
      stub_private_api
      app = create_application
      app_user_array = []
      3.times { |t| (app_user_array << create_no_usage_user(:application => app)) }
      2.times do |t|
        (app_user_array << create_low_usage_user(:application => app))
      end
      (app_user_array << create_active_user(:application => app))
      (app_user_array << create_no_usage_data_user(:application => app))
      get(:index, controller_params(:application_id => app.id, :view_name => "no_usage"))
      assert_response(200)
      expect(3).to(eq(JSON.parse(response.body)["application_users"].count))
      match_json(app_users_index_pattern(app, app_user_array[(0..2)], response.headers["X-Total-Count"], true))
    end
    it("index for no usage data view private") do
      stub_private_api
      app = create_application
      app_user_array = []
      3.times do |t|
        (app_user_array << create_no_usage_data_user(:application => app))
      end
      2.times { |t| (app_user_array << create_no_usage_user(:application => app)) }
      (app_user_array << create_low_usage_user(:application => app))
      (app_user_array << create_active_user(:application => app))
      get(:index, controller_params(:application_id => app.id, :view_name => "no_usage_data"))
      assert_response(200)
      expect(3).to(eq(JSON.parse(response.body)["application_users"].count))
      match_json(app_users_index_pattern(app, app_user_array[(0..2)], response.headers["X-Total-Count"], true))
    end
    it("index for deactivated users view private") do
      stub_private_api
      app = create_application
      app_user_array = []
      3.times do |t|
        (app_user_array << create_deactivated_user(:application => app))
      end
      2.times { |t| (app_user_array << create_no_usage_user(:application => app)) }
      (app_user_array << create_low_usage_user(:application => app))
      (app_user_array << create_active_user(:application => app))
      get(:index, controller_params(:application_id => app.id, :view_name => "deactivated"))
      assert_response(200)
      expect(3).to(eq(JSON.parse(response.body)["application_users"].count))
      match_json(app_users_index_pattern(app, app_user_array[(0..2)], response.headers["X-Total-Count"], true))
    end
    it("index for unlicensed users view private") do
      stub_private_api
      app = create_application
      app_user_array = []
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 3 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      3.times do |t|
        (app_user_array << create_no_usage_data_user(:application => app))
      end
      2.times do |t|
        (app_user_array << create_low_usage_user(:application => app, :contract_id => license.id))
      end
      get(:index, controller_params(:application_id => app.id, :view_name => "unlicensed"))
      assert_response(200)
      expect(3).to(eq(JSON.parse(response.body)["application_users"].count))
      match_json(app_users_index_pattern(app, app_user_array[(0..2)], response.headers["X-Total-Count"], true))
    end
    it("index for all user view private") do
      stub_private_api
      app = create_application
      app_user_array = []
      3.times do |t|
        (app_user_array << create_no_usage_data_user(:application => app))
      end
      2.times { |t| (app_user_array << create_no_usage_user(:application => app)) }
      (app_user_array << create_low_usage_user(:application => app))
      (app_user_array << create_active_user(:application => app))
      get(:index, controller_params(:application_id => app.id, :view_name => "all"))
      assert_response(200)
      expect(7).to(eq(JSON.parse(response.body)["application_users"].count))
      match_json(app_users_index_pattern(app, app_user_array, response.headers["X-Total-Count"], true))
    end
    it("index without view name private") do
      stub_private_api
      app = create_application
      app_user_array = []
      3.times do |t|
        (app_user_array << create_no_usage_data_user(:application => app))
      end
      2.times { |t| (app_user_array << create_no_usage_user(:application => app)) }
      (app_user_array << create_low_usage_user(:application => app))
      (app_user_array << create_active_user(:application => app))
      get(:index, controller_params(:application_id => app.id))
      assert_response(200)
      expect(7).to(eq(JSON.parse(response.body)["application_users"].count))
      match_json(app_users_index_pattern(app, app_user_array, response.headers["X-Total-Count"], true))
    end
    it("index with any random string in view name private") do
      stub_private_api
      app = create_application
      get(:index, controller_params(:application_id => app.id, :view_name => ("a" * 20)))
      assert_response(400)
      match_json([bad_request_error_pattern("view_name", :"It should be one of these values: 'active,low_usage,no_usage,no_usage_data,deactivated,unlicensed,all'", :code => :invalid_value)])
    end
    it("index with view name exceeds char limit private") do
      stub_private_api
      app = create_application
      get(:index, controller_params(:application_id => app.id, :view_name => ("a" * 51)))
      assert_response(400)
      match_json([bad_request_error_pattern("view_name", :too_long_too_short, :element_type => "characters", :current_count => 51, :min_count => 1, :max_count => 50, :code => :invalid_value)])
    end
    it("index with view name for a non managed application") do
      stub_private_api
      app = create_application(:status_id => Cmdb::Application::STATUS_CODES.key(:ignored))
      app_user_array = []
      3.times do |t|
        (app_user_array << create_no_usage_data_user(:application => app))
      end
      2.times { |t| (app_user_array << create_no_usage_user(:application => app)) }
      (app_user_array << create_low_usage_user(:application => app))
      (app_user_array << create_active_user(:application => app))
      get(:index, controller_params(:application_id => app.id, :view_name => "no_usage"))
      assert_response(200)
      expect(2).to(eq(JSON.parse(response.body)["application_users"].count))
      match_json(app_users_index_pattern(app, app_user_array[(3..4)], response.headers["X-Total-Count"], true))
    end
    it("index with view and department filter private") do
      stub_private_api
      app = create_application
      app_user_array = []
      (app_user_array << create_active_user(:application => app))
      department = create_department
      app_user = app_user_array.first
      Itil::DepartmentUser.create(:user_id => app_user.user_id, :department_id => department.id)
      get(:index, controller_params(:application_id => app.id, :view_name => "active", :filter => ("%5B%7B%22condition%22%3A%22department_id%22%2C%22operator%22%3A%22is%22%2C%22value%22%3A%22#{department.id}%22%7D%5D")))
      assert_response(200)
      expect(1).to(eq(JSON.parse(response.body)["application_users"].count))
      match_json(app_users_index_pattern(app, app_user_array, response.headers["X-Total-Count"], true))
      department.destroy
    end
    it("index with view and license type filter private") do
      stub_private_api
      ref_software = Directory::Software.find_or_create_by(:name => "microsoft 365")
      app = create_application(:name => "microsoft 365", :directory_ref_id => (ref_software&.id))
      app_user_array = []
      (app_user_array << create_active_user(:application => app, :additional_data => ({ :usage => ([{ :key => "google login", :value => "23", :metric => "login count" }, { :key => "License Type", :value => (["OFFICE 365 E2", "MS OFFICE"]) }]) })))
      (app_user_array << create_active_user(:application => app, :additional_data => ({ :usage => ([{ :key => "google login", :value => "23", :metric => "login count" }, { :key => "License Type", :value => (["OFFICE 365 E2", "MICROSOFT"]) }]) })))
      get(:index, controller_params(:application_id => app.id, :view_name => "active", :filter => "%5B%7B%22condition%22%3A%22license_type%22%2C%22operator%22%3A%22is%22%2C%22value%22%3A%22OFFICE 365 E2%2CMICROSOFT%22%7D%5D"))
      assert_response(200)
      expect(2).to(eq(JSON.parse(response.body)["application_users"].count))
      match_json(app_users_index_pattern(app, app_user_array, response.headers['X-Total-Count'], true))
    end
    it("index with multiple filters") do
      stub_private_api
      ref_software = Directory::Software.find_or_create_by(name: 'Microsoft Teams')
      app = create_application(:name => "Office 365", :directory_ref_id => (ref_software&.id))
      app_user_array = []
      (app_user_array << create_active_user(:application => app, :additional_data => ({ :usage => ([{ :key => "google login", :value => "23", :metric => "login count" }, { :key => "License Type", :value => (["OFFICE 365 E2", "MS OFFICE"]) }]) })))
      department = create_department
      app_user = app_user_array.first
      Itil::DepartmentUser.create(:user_id => app_user.user_id, :department_id => department.id)
      expected_result = []
      expected_result << app_user_array.first
      (app_user_array << create_active_user(:application => app, :additional_data => ({ :usage => ([{ :key => "google login", :value => "23", :metric => "login count" }, { :key => "License Type", :value => (["MS OFFICE", "MICROSOFT"]) }]) })))
      allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(Search::Utils.wrap_paginate(expected_result, 1, 0, 1)))
      get(:index, controller_params(application_id: app.id, view_name: 'active', filter: CGI.unescape('[{"condition":"department_id","operator":"is_in","value":"#{department.id}"},{"condition":"license_type","operator":"is_in","value":"MS OFFICE"}]')))
      assert_response(200)
      expect(1).to(eq(JSON.parse(response.body)["application_users"].count))
      match_json(app_users_index_pattern(app, [app_user_array.first], response.headers['X-Total-Count'], true))
      department.destroy
    end
    it("index with filter on no usage view") do
      stub_private_api
      app = create_application
      app_user_array = []
      3.times do |_itr|
        (app_user_array << create_no_usage_user(:application => app))
      end
      source = create_source
      add_source_to_app_user(:app_user => app_user_array.first, :source => source)
      add_source_to_app_user(:app_user => app_user_array.last, :source => source)
      expected_result = []
      expected_result << app_user_array.first
      expected_result << app_user_array.last
      allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(Search::Utils.wrap_paginate(expected_result, 1, 0, 2)))
      get(:index, controller_params(application_id: app.id, view_name: 'no_usage', filter: URI::DEFAULT_PARSER.unescape("%5B%7B%22condition%22%3A%22source%22%2C%22operator%22%3A%22is%22%2C%22value%22%3A%22#{source.choice_id}%22%7D%5D")))
      assert_response(200)
      expect(2).to(eq(JSON.parse(response.body)["application_users"].count))
      match_json(app_users_index_pattern(app, [app_user_array.first, app_user_array.last], response.headers["X-Total-Count"], true))
    end
    it("index with usage percentage filter") do
      stub_private_api
      app = create_application
      app_user_array = []
      3.times do |_itr|
        (app_user_array << create_active_user(:application => app))
      end
      app_user = app_user_array.first
      app_user.usage_data = 0
      app_user.save
      expected_result = []
      expected_result << app_user
      allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(Search::Utils.wrap_paginate(expected_result, 1, 0, 1)))
      get(:index, controller_params(application_id: app.id, view_name: 'all', filter: URI::DEFAULT_PARSER.unescape('%5B%7B%22condition%22%3A%22usage_percentage%22%2C%22operator%22%3A%22is_less_than%22%2C%22value%22%3A%2220%22%7D%5D')))
      assert_response(200)
      expect(1).to(eq(JSON.parse(response.body)["application_users"].count))
      match_json(app_users_index_pattern(app, [app_user], response.headers["X-Total-Count"], true))
    end
    it("index with date filter") do
      stub_private_api
      app = create_application
      app_user_array = []
      3.times do |_itr|
        (app_user_array << create_active_user(:application => app))
      end
      app_user = app_user_array.first
      app_user.first_used = (DateTime.now - 1.month)
      app_user.save
      expected_result = []
      expected_result << app_user_array.first
      allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(Search::Utils.wrap_paginate(expected_result, 1, 0, 1)))
      get(:index, controller_params(application_id: app.id, view_name: 'active', filter: CGI.unescape('[{"condition":"first_seen","operator":"is","value":"last_month"}]')))
      assert_response(200)
      expect(1).to(eq(JSON.parse(response.body)["application_users"].count))
      match_json(app_users_index_pattern(app, [app_user], response.headers["X-Total-Count"], true))
    end
    it("index with filter on deactivated view") do
      stub_private_api
      app = create_application
      app_user_array = []
      3.times do |_itr|
        (app_user_array << create_deactivated_user(:application => app))
      end
      source = create_source
      add_source_to_app_user(:app_user => app_user_array.first, :source => source)
      add_source_to_app_user(:app_user => app_user_array.last, :source => source)
      expected_result = []
      expected_result << app_user_array.first
      expected_result << app_user_array.last
      allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(Search::Utils.wrap_paginate(expected_result, 1, 0, 2)))
      get(:index, controller_params(application_id: app.id, view_name: 'deactivated', filter: URI::DEFAULT_PARSER.unescape("%5B%7B%22condition%22%3A%22source%22%2C%22operator%22%3A%22is%22%2C%22value%22%3A%22#{source.choice_id}%22%7D%5D")))
      assert_response(200)
      expect(2).to(eq(JSON.parse(response.body)["application_users"].count))
      match_json(app_users_index_pattern(app, [app_user_array.first, app_user_array.last], response.headers["X-Total-Count"], true))
    end
    it("index with all filter on active view") do
      stub_private_api
      app = create_application
      app_user = create_active_user(:application => app)
      get(:index, controller_params(:application_id => app.id, :view_name => "active", :filter => "all"))
      assert_response(200)
      expect(1).to(eq(JSON.parse(response.body)["application_users"].count))
      match_json(app_users_index_pattern(app, [app_user], response.headers["X-Total-Count"], true))
    end
    it('index with all filter on unlicensed view') do
      stub_private_api
      app = create_application
      app_user_array = []
      license = create_license(application_id: app.id, current_data_attributes: ({ license_count: 3 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      2.times do
        app_user_array << create_active_user(application: app, contract_id: license.id)
      end
      expected_result = []
      2.times do
        app_user = create_active_user(application: app)
        (app_user_array << app_user)
        (expected_result << app_user)
      end
      allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(Search::Utils.wrap_paginate(expected_result, 1, 0, 2)))
      get(:index, controller_params(application_id: app.id, view_name: 'unlicensed', order_by: 'first_used', order_type: 'asc'))
      assert_response(200)
      expect(2).to(eq(JSON.parse(response.body)['application_users'].count))
      match_json(app_users_index_pattern(app, expected_result, response.headers['X-Total-Count'], true))
    end
    context 'SaaS - index for additional usage columns' do
      Software::ApplicationUserConstants::DI_USAGE_SOURCES_BY_APP_NAME.each do |app_name, source|
        it("for #{app_name}") do
          stub_private_api
          ref_software = Directory::Software.find_or_create_by(name: app_name)
          app = create_application(name: app_name, directory_ref_id: ref_software&.id)
          src = create_app_source(source)
          app.sources = [src]
          app.save
          app_user_array = []
          allow_any_instance_of(Cmdb::Application).to receive(:user_usage_columns_fixed?).and_return(true)
          allow_any_instance_of(Cmdb::Application).to receive(:lookup_name).and_return(app_name)
          2.times do
            app_user_array << create_app_user(application: app, additional_data: construct_saas_app_user_additional_data(app.lookup_name))
          end
          get(:index, controller_params(application_id: app.id))
          assert_response(200)
          parsed_response = parse_response(response.body)
          usage_columns = Software::ApplicationUserConstants::DI_ADDITIONAL_COLUMNS_BY_APP_NAME[app.lookup_name]
          required_keys = usage_columns.keys
          expect(parsed_response['meta']['usage_columns']).to eq(usage_columns) if app.user_usage_columns_fixed?
          expect(parsed_response['application_users'][0]['additional_data'].keys).to eq(required_keys)
        end
      end
    end

    it("create with request body contains invalid keys") do
      app = create_application
      post(:create, construct_params(:application_id => app.id, :application_users => ({}), :sresu => ({})))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["errors"], [bad_request_error_pattern("sresu", :"Unexpected/invalid field in request", :code => :invalid_field)])
    end
    it("create with empty users hash") do
      app = create_application
      post(:create, construct_params(:application_id => app.id, :application_users => ([{}])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"][0], bad_request_error_pattern_with_additional_fields("user_id", nil, :"This field cannot be empty", :http_code => 400, :code => :missing_field))
    end
    it("create with users exceeding allowd limit") do
      app = create_application
      users = []
      (Software::ApplicationUserConstants::MAX_ALLOWED_USER + 1).times do |t|
        (users << { :user_id => t })
      end
      post(:create, construct_params(:application_id => app.id, :application_users => users))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_json(:code => "max_app_user", :message => "Users can have maximum of 100 values")
    end
    it("create by allowing users of non array type") do
      app = create_application
      post(:create, construct_params(:application_id => app.id, :application_users => ({ :user_id => @account.users.first.id })))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_json(:code => "array_invalid_format", :message => "It should contain elements that are in the 'Array' format")
    end
    it("create with no mandatory fields") do
      app = create_application
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 1 }))
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :license_id => license.display_id }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"][0], bad_request_error_pattern_with_additional_fields("user_id", nil, :"This field cannot be empty", :http_code => 400, :code => :missing_field))
    end
    it("create with both user id and email fields") do
      app = create_application
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_id => 1, :user_email => Faker::Internet.email }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("user_email", nil, :"Provide either user ID or email", :http_code => 400, :code => :too_many_contact_identifiers)])
    end
    it("create with no mandatory fields for multiple users") do
      app = create_application
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 1 }))
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :license_id => license.display_id }, { :license_id => nil }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"][0], bad_request_error_pattern_with_additional_fields("user_id", nil, :"This field cannot be empty", :http_code => 400, :code => :missing_field))
      match_custom_json(actual_response["application_users"][0]["errors"][0], bad_request_error_pattern_with_additional_fields("user_id", nil, :"This field cannot be empty", :http_code => 400, :code => :missing_field))
    end
    it("create by passing string as user id") do
      app = create_application
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_id => "string" }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("user_id", nil, :"The value provided is of type String.It should be of type Positive Integer", :http_code => 400, :code => :datatype_mismatch)])
    end
    it("create by passing string as license id") do
      app = create_application
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_id => @account.users.first.id, :license_id => "string" }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("license_id", nil, :"The value provided is of type String.It should be of type Positive Integer", :http_code => 400, :code => :datatype_mismatch)])
    end
    it("create by passing negative integer in user id") do
      app = create_application
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_id => -1 }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("user_id", nil, :"It should be of type Positive Integer", :http_code => 400, :code => :invalid_value)])
    end
    it("create by passing negative integer in license id") do
      app = create_application
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_id => @account.users.first.id, :license_id => -1 }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("license_id", nil, :"It should be of type Positive Integer", :http_code => 400, :code => :invalid_value)])
    end
    it("create by passing non existing user") do
      app = create_application
      user_id = 10000
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_id => user_id }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("user_id", nil, :"There is no user who corresponds to this ID: #{user_id}", :http_code => 400, :code => :invalid_value)])
    end
    it("create by passing invalid license") do
      app = create_application
      license_id = 1000
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_id => @account.users.first.id, :license_id => license_id }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("license_id", nil, :"There is no license with ID: #{license_id} for application with ID: #{app.id}", :http_code => 400, :code => :invalid_value)])
    end
    it("create by passing non managed application") do
      user = add_new_user(@account)
      app = create_application
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 1 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      app.status_id = Cmdb::Application::STATUS_CODES.key(:ignored)
      app.save
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_id => user.id, :license_id => license.display_id }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("license_id", nil, :"No matches found. Please check if the software is classified as \"Managed\".", :http_code => 400, :code => :invalid_value)])
    end
    it("create with license in draft state") do
      user = add_new_user(@account)
      app = create_application(:status_id => 3)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 1 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:draft])
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_id => user.id, :license_id => license.display_id }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      expect(actual_response["application_users"][0]["errors"][0]["message"]).to(eq("Not a valid contract"))
    end
    it("create with license which does not have insufficient count") do
      user1 = add_new_user(@account)
      user2 = add_new_user(@account)
      app = create_application(:status_id => 3)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 1 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_id => user1.id, :license_id => license.display_id }, { :user_id => user2.id, :license_id => license.display_id }])))
      assert_response(207)
      actual_response = parse_response(response.body)
      expect(actual_response["application_users"][1]["errors"][0]["message"]).to(eq("No licenses available"))
    end
    it("create for multiple user failure") do
      user1 = add_new_user(@account)
      user2 = add_new_user(@account)
      app = create_application(:status_id => 3)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 2 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:draft])
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_id => user1.id, :license_id => license.display_id }, { :user_id => user2.id, :license_id => license.display_id }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      expect(actual_response["application_users"][0]["errors"][0]["message"]).to(eq("Not a valid contract"))
      expect(actual_response["application_users"][1]["errors"][0]["message"]).to(eq("Not a valid contract"))
    end
    it("create by giving allocated date in invalid format") do
      user = add_new_user(@account)
      app = create_application(:status_id => 3)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 1 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_id => user.id, :license_id => license.display_id, :allocated_date => "15/8/47" }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("allocated_date", nil, :"It should be a valid date in the 'combined date and time ISO8601' format", :http_code => 400, :code => :invalid_value)])
    end
    it("create by giving first used date in invalid format") do
      user = add_new_user(@account)
      app = create_application(:status_id => 3)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 1 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_id => user.id, :license_id => license.display_id, :first_used => "31/10/47" }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("first_used", nil, :"It should be a valid date in the 'combined date and time ISO8601' format", :http_code => 400, :code => :invalid_value)])
    end
    it("create by giving last used date in invalid format") do
      user = add_new_user(@account)
      app = create_application(:status_id => 3)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 1 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_id => user.id, :license_id => license.display_id, :last_used => "12/12/47" }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("last_used", nil, :"It should be a valid date in the 'combined date and time ISO8601' format", :http_code => 400, :code => :invalid_value)])
    end
    it("create for single user successfully") do
      user = add_new_user(@account)
      app = create_application(:status_id => 3)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 1 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_id => user.id, :license_id => license.display_id, :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]) }])))
      assert_response(201)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0], app_users_success_pattern(app.id, app.application_users.find_by(:user_id => user.id).id))
      expect(app.reload.users_count).to(eq(app.reload.application_users.count))
    end
    it("create for existing user") do
      app = create_application
      app_user = create_app_user(:application => app)
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_id => app_user.user_id }])))
      assert_response(200)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0], app_users_success_pattern(app.id, app_user.id))
    end
    it("create with user email") do
      app = create_application
      user_email = Faker::Internet.email
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_email => user_email }])))
      assert_response(201)
      actual_response = parse_response(response.body)
      user = User.where(:email => user_email).first
      expect(user).to_not(be_nil)
      match_custom_json(actual_response["application_users"][0], app_users_success_pattern(app.id, app.application_users.find_by(:user_id => user.id).id))
      expect(app.reload.users_count).to(eq(app.reload.application_users.count))
    end
    it("create with user email with error") do
      begin
        (allow_any_instance_of(UserCreateService).to(receive(:call).and_return(nil))
        app = create_application
        user_email = Faker::Internet.email
        post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_email => user_email }])))
        assert_response(400)
        actual_response = parse_response(response.body)
        user = User.where(:email => user_email).first
        expect(user).to(be_nil)
        match_custom_json(actual_response["application_users"][0]["errors"], {}))
      ensure

      end
    end
    it("create with user email of existing app user entry") do
      app = create_application
      app_user = create_app_user(:application => app)
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_email => app_user.user.email }])))
      assert_response(200)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0], app_users_success_pattern(app.id, app_user.id))
    end
    it("create with case sensitive user email of existing app user entry") do
      app = create_application
      app_user = create_app_user(:application => app)
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_email => app_user.user.email.upcase }])))
      assert_response(200)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0], app_users_success_pattern(app.id, app_user.id))
    end
    it("create with existing user email") do
      user = add_new_user(@account)
      app = create_application
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_email => user.email }])))
      assert_response(201)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0], app_users_success_pattern(app.id, app.application_users.find_by(:user_id => user.id).id))
    end
    it("create with deleted user email") do
      user = add_new_user(@account)
      user.deleted = true
      user.save!
      app = create_application
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_email => user.email }])))
      assert_response(201)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0], app_users_success_pattern(app.id, app.application_users.find_by(:user_id => user.id).id))
    end
    it("create with deleted user id private") do
      stub_private_api
      user = add_new_user(@account)
      user.deleted = true
      user.save!
      app = create_application
      user_id = rand(1000..2000)
      post(:create, construct_params(application_id: app.id, application_users: ([{ user_id: user_id }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['application_users'][0]['errors'], [bad_request_error_pattern_with_additional_fields(:user_id, nil, :"There is no user who corresponds to this ID: #{user_id}", http_code: 400, code: :invalid_value)])
    end
    it("create for multiple users successfully") do
      user1 = add_new_user(@account)
      user2 = add_new_user(@account)
      app = create_application(:status_id => 3)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 2 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_id => user1.id, :license_id => license.display_id, :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]) }, { :user_id => user2.id, :license_id => license.display_id }])))
      assert_response(201)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0], app_users_success_pattern(app.id, app.application_users.find_by(:user_id => user1.id).id))
      match_custom_json(actual_response["application_users"][1], app_users_success_pattern(app.id, app.application_users.find_by(:user_id => user2.id).id))
      expect(app.reload.users_count).to(eq(app.reload.application_users.count))
    end
    it("create for multiple users with combination of email and id successfully") do
      user1 = add_new_user(@account)
      user2 = add_new_user(@account)
      app = create_application(:status_id => 3)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 2 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_id => user1.id, :license_id => license.display_id, :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]) }, { :user_email => user2.email, :license_id => license.display_id }])))
      assert_response(201)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0], app_users_success_pattern(app.id, app.application_users.find_by(:user_id => user1.id).id))
      match_custom_json(actual_response["application_users"][1], app_users_success_pattern(app.id, app.application_users.find_by(:user_id => user2.id).id))
    end
    it("create with invalid user email") do
      app = create_application
      user_email = "test_create_with_invalid_user_email"
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_email => user_email }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['application_users'][0]['errors'], [
        bad_request_error_pattern_with_additional_fields(:user_email, nil, :'It should be in the \'valid email address\' format', http_code: 400, code: :invalid_value)
      ])
    end
    it("create by passing more than 10 source strings") do
      app = create_application(:status_id => 3)
      user = add_new_user(@account)
      sources = []
      11.times { |i| (sources << "source_#{i}") }
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_id => user.id, :sources => sources }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['application_users'][0]['errors'], [
        bad_request_error_pattern_with_additional_fields('sources', nil, :'Sources can have maximum of 10 values', http_code: 400, code: :invalid_value)
      ])
    end
    it("create by passing integer in sources") do
      app = create_application(:status_id => 3)
      user = add_new_user(@account)
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_id => user.id, :sources => ([1]) }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['application_users'][0]['errors'], [bad_request_error_pattern_with_additional_fields('sources', '[0]', :'It should be of type String', http_code: 400, code: :datatype_mismatch)])
    end
    it("create with sources of non array type") do
      app = create_application(:status_id => 3)
      user = add_new_user(@account)
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_id => user.id, :sources => 1 }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("sources", nil, :datatype_mismatch, :http_code => 400, :expected_data_type => (Array), :prepend_msg => :input_received, :given_data_type => (Integer), :code => :datatype_mismatch)])
    end
    it("create with sources containing extra spaces") do
      app = create_application(:status_id => 3)
      user = add_new_user(@account)
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_id => user.id, :sources => (["  source1", "source2  ", "  source3  "]) }])))
      assert_response(201)
      app_user = Cmdb::ApplicationUser.find_by(:user_id => user.id)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0], app_users_success_pattern(app.id, app_user.id))
    end
    it("create by passing sources as string which exceeds allowed char limit") do
      app = create_application(:status_id => 3)
      user = add_new_user(@account)
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_id => user.id, :sources => ([("a" * 51)]) }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['application_users'][0]['errors'], [bad_request_error_pattern_with_additional_fields('sources', '[0]', :too_long_too_short, http_code: 400, element_type: 'characters', current_count: 51, min_count: 1, max_count: 50, code: :invalid_value)])
    end
    it("create by passing source which exceeds allowed char limit") do
      app = create_application(:status_id => 3)
      user = add_new_user(@account)
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_id => user.id, :source => ("a" * 51) }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("source", nil, :too_long_too_short, :http_code => 400, :element_type => "characters", :current_count => 51, :min_count => 1, :max_count => 50, :code => :invalid_value)])
    end
    it("create by passing integer as source") do
      app = create_application(:status_id => 3)
      user = add_new_user(@account)
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_id => user.id, :source => 1 }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("source", nil, :"The value provided is of type Integer.It should be of type String", :http_code => 400, :code => :datatype_mismatch)])
    end
    it("create by passing both source and sources") do
      app = create_application(:status_id => 3)
      user = add_new_user(@account)
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_id => user.id, :source => ("desktop_" + Time.now.to_i.to_s), :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]) }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("source", nil, :"Provide either source or sources", :http_code => 400, :code => :datatype_mismatch)])
    end
    it("create with single source as string") do
      user = add_new_user(@account)
      app = create_application(:status_id => 3)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 1 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_id => user.id, :license_id => license.display_id, :source => ("desktop_" + Time.now.to_i.to_s) }])))
      assert_response(201)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0], app_users_success_pattern(app.id, app.application_users.find_by(:user_id => user.id).id))
    end
    it("create without manage ci privilege") do
      app = create_application(status_id: 3)
      allow_any_instance_of(ApiApplicationController).to(receive(:api_current_user).and_return(@user))
      post(:create, construct_params(application_id: app.id, application_users: ([{ user_id: @user.id, sources: 1 }])))
      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    end
    it("create without cmdb featue") do
      begin
        (@account.features.cmdb.destroy
        @account.reload
        app = create_application(:status_id => 3)
        user = add_new_user(@account)
        post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_id => user.id }])))
        assert_response(403)
        match_json(request_error_pattern(:require_feature, :feature => "Cmdb")))
      ensure
        @account.features.cmdb.create
      end
    end
    it("create should set allocated date") do
      user = add_new_user(@account)
      app = create_application(:status_id => 3)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 1 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_id => user.id, :license_id => license.display_id, :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]) }])))
      assert_response(201)
      actual_response = parse_response(response.body)
      created_app_user = app.application_users.find_by(:user_id => user.id)
      match_custom_json(actual_response["application_users"][0], app_users_success_pattern(app.id, created_app_user.id))
      assert_in_delta(created_app_user.updated_at, created_app_user.allocated_date, 1.second)
    end
    it("create should set allocated date if provided manually") do
      user = add_new_user(@account)
      app = create_application(:status_id => 3)
      new_allocated_date = (Time.now.utc - 5.days)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 1 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :user_id => user.id, :license_id => license.display_id, :allocated_date => new_allocated_date.utc.iso8601, :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]) }])))
      assert_response(201)
      actual_response = parse_response(response.body)
      created_app_user = app.application_users.find_by(:user_id => user.id)
      match_custom_json(actual_response["application_users"][0], app_users_success_pattern(app.id, created_app_user.id))
      assert_in_delta(new_allocated_date, created_app_user.allocated_date, 1.second)
    end
    it("create with additional data as empty hash") do
      user = add_new_user(@account)
      app = create_application(:status_id => 3)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 2 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :additional_data => ({}), :user_id => user.id, :license_id => license.display_id, :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]) }])))
      assert_response(201)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0], app_users_success_pattern(app.id, app.application_users.find_by(:user_id => user.id).id))
    end
    it("create with additional data as nil") do
      user = add_new_user(@account)
      app = create_application(:status_id => 3)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 2 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :additional_data => nil, :user_id => user.id, :license_id => license.display_id, :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]) }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_json([{ :field => "additional_data", :message => "Unexpected/invalid field in request", :code => "invalid_field" }])
    end
    it("create with additional data as array") do
      user = add_new_user(@account)
      app = create_application(:status_id => 3)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 2 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :additional_data => ([]), :user_id => user.id, :license_id => license.display_id, :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]) }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("additional_data", nil, :"The value provided is of type Array.It should be of type key/value pair", :http_code => 400, :code => :datatype_mismatch)])
    end
    it("create with additional data as string") do
      user = add_new_user(@account)
      app = create_application(:status_id => 3)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 2 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :additional_data => ("string_" + Time.now.to_i.to_s), :user_id => user.id, :license_id => license.display_id, :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]) }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['errors'], [bad_request_error_pattern(:additional_data, :invalid_field, message: 'Unexpected/invalid field in request')])
    end
    it("create with usage as string") do
      user = add_new_user(@account)
      app = create_application(:status_id => 3)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 2 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :additional_data => ({ :usage => ("string_" + Time.now.to_i.to_s) }), :user_id => user.id, :license_id => license.display_id, :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]) }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['errors'], [bad_request_error_pattern(:usage, :invalid_field, message: 'Unexpected/invalid field in request')])
    end
    it("create with invalid usage values for multiple users") do
      user1 = add_new_user(@account)
      user2 = add_new_user(@account)
      app = create_application(:status_id => 3)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 2 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :additional_data => ({ :usage => ({}) }), :user_id => user1.id, :license_id => license.display_id }, { :additional_data => ({ :usage => ("string_" + Time.now.to_i.to_s) }), :user_id => user2.id, :license_id => license.display_id }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['errors'], [bad_request_error_pattern(:usage, :invalid_field, message: 'Unexpected/invalid field in request')])
    end
    it("create with usage as nil") do
      user = add_new_user(@account)
      app = create_application(:status_id => 3)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 2 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :additional_data => ({ :usage => nil }), :user_id => user.id, :license_id => license.display_id, :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]) }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_json([{ :field => "usage", :message => "Unexpected/invalid field in request", :code => "invalid_field" }])
    end
    it("create with usage as nil for multiple users") do
      user1 = add_new_user(@account)
      user2 = add_new_user(@account)
      app = create_application(:status_id => 3)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 2 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :additional_data => ({ :usage => nil }), :user_id => user1.id, :license_id => license.display_id }, { :additional_data => ({ :usage => nil }), :user_id => user2.id, :license_id => license.display_id }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_json([{ :field => "usage", :message => "Unexpected/invalid field in request", :code => "invalid_field" }])
    end
    it("create with usage as hash") do
      user = add_new_user(@account)
      app = create_application(:status_id => 3)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 2 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :additional_data => ({ :usage => ({}) }), :user_id => user.id, :license_id => license.display_id, :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]) }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("usage", nil, :"The value provided is of type key/value pair.It should be of type Array", :http_code => 400, :code => :datatype_mismatch)])
    end
    it("create with string in usage array") do
      user = add_new_user(@account)
      app = create_application(:status_id => 3)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 2 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      post(:create, construct_params(application_id: app.id, application_users: ([{ additional_data: ({ usage: ({}) }), user_id: user.id, license_id: license.display_id }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['application_users'][0]['errors'], [bad_request_error_pattern_with_additional_fields('usage', nil, :'The value provided is of type key/value pair.It should be of type Array', http_code: 400, code: :datatype_mismatch)])
    end
    it("create with key as nil") do
      user = add_new_user(@account)
      app = create_application(:status_id => 3)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 2 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :additional_data => ({ :usage => ([{ :key => nil, :value => 10 }]) }), :user_id => user.id, :license_id => license.display_id, :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]) }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['application_users'][0]['errors'], [bad_request_error_pattern_with_additional_fields('key', nil, :'It should not be blank as this is a mandatory field', http_code: 400, code: :datatype_mismatch)])
    end
    it("create with key as integer") do
      user = add_new_user(@account)
      app = create_application(:status_id => 3)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 2 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :additional_data => ({ :usage => ([{ :key => 20, :value => 10 }]) }), :user_id => user.id, :license_id => license.display_id, :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]) }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("key", nil, :"The value provided is of type Integer.It should be of type String", :http_code => 400, :code => :datatype_mismatch)])
    end
    it("create with value as nil") do
      user = add_new_user(@account)
      app = create_application(:status_id => 3)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 2 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :additional_data => ({ :usage => ([{ :key => "GPlus Photos used quota", :value => nil }]) }), :user_id => user.id, :license_id => license.display_id, :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]) }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['application_users'][0]['errors'], [bad_request_error_pattern_with_additional_fields('value', nil, :'It should not be blank as this is a mandatory field', http_code: 400, code: :datatype_mismatch)])
    end
    it("create with value as string") do
      user = add_new_user(@account)
      app = create_application(:status_id => 3)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 2 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :additional_data => ({ :usage => ([{ :key => "GPlus Photos used quota", :value => "limited" }]) }), :user_id => user.id, :license_id => license.display_id, :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]) }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("value", nil, :"The value provided is of type String.Either Positive Integer or Array of Strings are allowed", :http_code => 400, :code => :invalid_value)])
    end
    it("create with multiple invalid values for value") do
      user = add_new_user(@account)
      app = create_application(:status_id => 3)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 2 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :additional_data => ({ :usage => ([{ :key => "GPlus Photos used quota", :value => "limited" }, { :key => "Signed in applications", :value => -10 }]) }), :user_id => user.id, :license_id => license.display_id }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("value", nil, :"The value provided is of type String.Either Positive Integer or Array of Strings are allowed", :http_code => 400, :code => :invalid_value), bad_request_error_pattern_with_additional_fields("value", nil, :"It should be of type Positive Integer", :http_code => 400, :code => :invalid_value)])
    end
    it("create with value has more than 100 strings in array") do
      user = add_new_user(@account)
      app = create_application(:status_id => 3)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 2 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :additional_data => ({ :usage => ([{ :key => "Signed in applications", :value => (["test"] * 101) }]) }), :user_id => user.id, :license_id => license.display_id, :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]) }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['application_users'][0]['errors'], [
        bad_request_error_pattern_with_additional_fields('value', nil, :'Usage can have maximum of 100 values', http_code: 400, code: :invalid_value)
      ])
    end
    it("create with metric as nil") do
      user = add_new_user(@account)
      app = create_application(:status_id => 3)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 2 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :additional_data => ({ :usage => ([{ :key => "GPlus Photos used quota", :value => 10, :metric => nil }]) }), :user_id => user.id, :license_id => license.display_id, :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]) }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['application_users'][0]['errors'], [bad_request_error_pattern_with_additional_fields('metric', nil, :'The value provided is of type Null.It should be of type String', http_code: 400, code: :datatype_mismatch)])
    end
    it("create with metric as integer") do
      user = add_new_user(@account)
      app = create_application(:status_id => 3)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 2 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :additional_data => ({ :usage => ([{ :key => "GPlus Photos used quota", :value => 10, :metric => -1 }]) }), :user_id => user.id, :license_id => license.display_id, :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]) }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("metric", nil, :"The value provided is of type Integer.It should be of type String", :http_code => 400, :code => :datatype_mismatch)])
    end
    it("create with metric and source as integer") do
      user = add_new_user(@account)
      app = create_application(:status_id => 3)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 2 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :additional_data => ({ :usage => ([{ :key => "GPlus Photos used quota", :value => 10, :metric => -1 }]) }), :user_id => user.id, :license_id => license.display_id, :source => -1 }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("source", nil, :"The value provided is of type Integer.It should be of type String", :http_code => 400, :code => :datatype_mismatch), bad_request_error_pattern_with_additional_fields("metric", nil, :"The value provided is of type Integer.It should be of type String", :http_code => 400, :code => :datatype_mismatch)])
    end
    it("create with invalid value for last sync date") do
      user = add_new_user(@account)
      app = create_application(:status_id => 3)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 2 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :additional_data => ({ :usage => ([{ :key => "GPlus Photos used quota", :value => 10, :metric => "GB" }]), :last_sync_date => "invalid_date" }), :user_id => user.id, :license_id => license.display_id, :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]) }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("last_sync_date", nil, :"It should be a valid date in the 'combined date and time ISO8601' format", :http_code => 400, :code => :invalid_value)])
    end
    it("create with valid additional data for single user") do
      user = add_new_user(@account)
      app = create_application(:status_id => 3)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 2 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      post(:create, construct_params(:application_id => app.id, :application_users => ([{ :additional_data => ({ :usage => ([{ :key => "Signed in applications", :value => (["OneDrive", "Outlook", "SharePoint"]) }]), :last_sync_date => "2019-10-10T00:00:00Z" }), :user_id => user.id, :license_id => license.display_id, :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]) }])))
      assert_response(201)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0], app_users_success_pattern(app.id, app.application_users.find_by(:user_id => user.id).id))
      expect(app.reload.users_count).to(eq(app.reload.application_users.count))
    end
    it("create with valid additional data for multiple users") do
      user1 = add_new_user(@account)
      user2 = add_new_user(@account)
      app = create_application(:status_id => 3)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 2 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      create_params = { :application_id => app.id, :application_users => ([{ :user_id => user1.id, :license_id => license.display_id, :source => "Gsuite", :additional_data => ({ :usage => ([{ :key => "Drive used quota", :value => 20, :metric => "MB" }, { :key => "Gmail used quota", :value => 3, :metric => "GB" }]), :last_sync_date => "2019-10-10T00:00:00Z" }) }, { :user_id => user2.id, :license_id => license.display_id, :sources => (["API"]), :additional_data => ({ :usage => ([{ :key => "GPlus Photos used quota", :value => 20, :metric => "MB" }, { :key => "Gmail used quota", :value => 3, :metric => "GB" }]), :last_sync_date => "2019-10-10T00:00:00Z" }) }]) }
      app.update_column(:is_synced_to_central, true)
      post(:create, construct_params(create_params))
      assert_response(201)
      actual_response = parse_response(response.body)
      expect(app.reload.is_synced_to_central).to(eq(false))
      match_custom_json(actual_response["application_users"][0], app_users_success_pattern(app.id, app.application_users.find_by(:user_id => user1.id).id))
      match_custom_json(actual_response["application_users"][1], app_users_success_pattern(app.id, app.application_users.find_by(:user_id => user2.id).id))
      expect(app.reload.users_count).to(eq(app.reload.application_users.count))
    end
    it("license update without changing allocated date") do
      user = add_new_user(@account)
      app = create_application(:status_id => 3)
      new_license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 1 }))
      new_license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      allocated_date = (Time.now.utc - 2.days)
      app_user = create_app_user(:application => app, :allocated_date => allocated_date)
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => app_user.user_id, :license_id => new_license.display_id, :allocated_date => allocated_date }])))
      assert_response(200)
      app_user.reload
      expect((app_user.allocated_date.utc.ctime == allocated_date.ctime)).to(be_truthy)
    end
    it('license update for deactivated user') do
      app = create_application(status_id: 3)
      new_license = create_license(application_id: app.id, current_data_attributes: ({ license_count: 1 }))
      new_license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      app_user = create_deactivated_user(application: app)
      put(:update, construct_params(application_id: app.id, application_users: ([{ user_id: app_user.user_id, license_id: new_license.display_id}])))
      assert_response(200)
      app_user.reload
      expect(app_user.contract_id).to be_eql(new_license.id)
    end
    it('remove license for deactivated user') do
      app = create_application(status_id: 3)
      new_license = create_license(application_id: app.id, current_data_attributes: ({ license_count: 1 }))
      new_license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      app_user = create_deactivated_user(application: app, contract_id: new_license.id)
      put(:update, construct_params(application_id: app.id, application_users: ([{ user_id: app_user.user_id, license_id: nil}])))
      assert_response(200)
      app_user.reload
      expect(app_user.contract_id).to be_eql(nil)
    end
    it("update should replace allocated date") do
      app = create_application(:status_id => 3)
      existing_allocated_date = (Time.now.utc - 5.days)
      app_user = create_app_user(:application => app)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 1 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => app_user.user_id, :license_id => license.display_id, :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]) }])))
      assert_response(200)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0], app_users_success_pattern(app.id, app_user.id))
      app_user.reload
      assert_in_delta(app_user.updated_at, app_user.allocated_date, 1.second)
    end
    it("update should remove allocated date if contract is removed") do
      app = create_application(:status_id => 3)
      existing_allocated_date = (Time.now.utc - 5.days)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 1 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      app_user = create_app_user(:application => app, :contract_id => license.id, :allocated_date => existing_allocated_date)
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => app_user.user_id, :license_id => nil }])))
      assert_response(200)
      app_user.reload
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0], app_users_success_pattern(app.id, app_user.id))
      expect(app_user.contract_id).to(be_nil)
      expect(app_user.allocated_date).to(be_nil)
    end
    it("update should not replace allocated date if provided manually") do
      app = create_application(:status_id => 3)
      new_allocated_date = (Time.now.utc - 5.days)
      app_user = create_app_user(:application => app)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 1 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => app_user.user_id, :license_id => license.display_id, :allocated_date => new_allocated_date.utc.iso8601, :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]) }])))
      assert_response(200)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0], app_users_success_pattern(app.id, app_user.id))
      app_user.reload
      assert_in_delta(new_allocated_date, app_user.allocated_date, 1.second)
    end
    it("update with request body contains invalid keys") do
      app = create_application
      put(:update, construct_params(:application_id => app.id, :application_users => ({}), :sresu => ({})))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["errors"], [bad_request_error_pattern("sresu", :"Unexpected/invalid field in request", :code => :invalid_field)])
    end
    it("update with empty users hash") do
      app = create_application
      put(:update, construct_params(:application_id => app.id, :application_users => ([{}])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("user_id", nil, :"This field cannot be empty", :http_code => 400, :code => :missing_field)])
    end
    it("update with users exceeding allowed limit") do
      app = create_application
      users = []
      (Software::ApplicationUserConstants::MAX_ALLOWED_USER + 1).times do |t|
        (users << { :user_id => t })
      end
      put(:update, construct_params(:application_id => app.id, :application_users => users))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_json(:code => "max_app_user", :message => "Users can have maximum of 100 values")
    end
    it("update by allowing users of non array type") do
      app = create_application
      app_user = create_app_user(:application => app)
      put(:update, construct_params(:application_id => app.id, :application_users => ({ :user_id => app_user.user_id })))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_json(:code => "array_invalid_format", :message => "It should contain elements that are in the 'Array' format")
    end
    it("update with no mandatory fields") do
      app = create_application
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 1 }))
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :license_id => license.display_id }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("user_id", nil, :"This field cannot be empty", :http_code => 400, :code => :missing_field)])
    end
    it("update with no mandatory fields for multiple users") do
      app = create_application
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 1 }))
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :license_id => license.display_id }, { :license_id => nil }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("user_id", nil, :"This field cannot be empty", :http_code => 400, :code => :missing_field)])
      match_custom_json(actual_response["application_users"][1]["errors"], [bad_request_error_pattern_with_additional_fields("user_id", nil, :"This field cannot be empty", :http_code => 400, :code => :missing_field)])
    end
    it("update by passing string as user id") do
      app = create_application
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => "string" }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("user_id", nil, :"The value provided is of type String.It should be of type Positive Integer", :http_code => 400, :code => :datatype_mismatch)])
    end
    it("update by passing string as license id") do
      app = create_application
      app_user = create_app_user(:application => app)
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => app_user.user_id, :license_id => "string" }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("license_id", nil, :"The value provided is of type String.It should be of type Positive Integer", :http_code => 400, :code => :datatype_mismatch)])
    end
    it("update by passing negative integer in user id") do
      app = create_application
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => -1 }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("user_id", nil, :"It should be of type Positive Integer", :http_code => 400, :code => :invalid_value)])
    end
    it("update by passing negative integer in license id") do
      app = create_application
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => @account.users.first.id, :license_id => -1 }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("license_id", nil, :"It should be of type Positive Integer", :http_code => 400, :code => :invalid_value)])
    end
    it("update by passing non existing user") do
      app = create_application
      user_id = 10000
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => user_id }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("user_id", nil, :"There is no user who corresponds to this ID: #{user_id}", :http_code => 400, :code => :invalid_value)])
    end
    it("update by passing invalid license") do
      app = create_application
      app_user = create_app_user(:application => app)
      license_id = 1000
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => app_user.user_id, :license_id => license_id }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("license_id", nil, :"There is no license with ID: #{license_id} for application with ID: #{app.id}", :http_code => 400, :code => :invalid_value)])
    end
    it("update with license in draft state") do
      user = add_new_user(@account)
      app = create_application(:status_id => 3)
      app_user = create_app_user(:application => app)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 1 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:draft])
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => app_user.user_id, :license_id => license.display_id }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      expect(actual_response["application_users"][0]["errors"][0]["message"]).to(eq("Not a valid contract"))
      expect(actual_response["application_users"][0]["errors"][0]["code"]).to(eq("invalid_license"))
    end
    it("update with license which does not have insufficient count") do
      app = create_application(:status_id => 3)
      app_user1 = create_app_user(:application => app)
      app_user2 = create_app_user(:application => app)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 1 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => app_user1.user_id, :license_id => license.display_id }, { :user_id => app_user2.user_id, :license_id => license.display_id }])))
      assert_response(207)
      actual_response = parse_response(response.body)
      expect(actual_response["application_users"][1]["errors"][0]["message"]).to(eq("No licenses available"))
      expect(actual_response["application_users"][1]["errors"][0]["code"]).to(eq("invalid_license_count"))
    end
    it("reset license to nil through update") do
      app = create_application(:status_id => 3)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 1 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      app_user = create_app_user(:application => app, :contract_id => license.id)
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => app_user.user_id, :license_id => nil }])))
      assert_response(200)
      app_user.reload
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0], app_users_success_pattern(app.id, app_user.id))
      expect(app_user.contract_id).to(be_nil)
    end
    it("update for invalid user") do
      app = create_application(:status_id => 3)
      invalid_id = 12345
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => invalid_id }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      expect(actual_response["application_users"][0]["errors"][0]["message"]).to(eq("There is no user who corresponds to this ID: #{invalid_id}"))
    end
    it("update for user not associated to app") do
      app = create_application(:status_id => 3)
      user = add_new_user(@account)
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => user.id }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      expect(actual_response["application_users"][0]["errors"][0]["message"]).to(eq("The user who corresponds to this ID: #{user.id} is not associated with the application with ID: #{app.id}"))
    end
    it("update for multiple user failure") do
      app = create_application(:status_id => 3)
      app_user1 = create_app_user(:application => app)
      app_user2 = create_app_user(:application => app)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 2 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:draft])
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => app_user1.user_id, :license_id => license.display_id }, { :user_id => app_user2.user_id, :license_id => license.display_id }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      expect(actual_response["application_users"][0]["errors"][0]["message"]).to(eq("Not a valid contract"))
      expect(actual_response["application_users"][1]["errors"][0]["message"]).to(eq("Not a valid contract"))
    end
    it("update by giving allocated date in invalid format") do
      app = create_application(:status_id => 3)
      app_user = create_app_user(:application => app)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 1 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => app_user.user_id, :license_id => license.display_id, :allocated_date => "15/8/47" }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("allocated_date", nil, :"It should be a valid date in the 'combined date and time ISO8601' format", :http_code => 400, :code => :invalid_value)])
    end
    it("update by giving first used date in invalid format") do
      app = create_application(:status_id => 3)
      app_user = create_app_user(:application => app)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 1 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => app_user.user_id, :license_id => license.display_id, :first_used => "31/10/47" }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("first_used", nil, :"It should be a valid date in the 'combined date and time ISO8601' format", :http_code => 400, :code => :invalid_value)])
    end
    it("update by giving last used date in invalid format") do
      app = create_application(:status_id => 3)
      app_user = create_app_user(:application => app)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 1 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => app_user.user_id, :license_id => license.display_id, :last_used => "12/12/47" }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("last_used", nil, :"It should be a valid date in the 'combined date and time ISO8601' format", :http_code => 400, :code => :invalid_value)])
    end
    it("successful update for single user") do
      app = create_application(:status_id => 3)
      app_user = create_app_user(:application => app)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 1 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => app_user.user_id, :license_id => license.display_id, :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]) }])))
      assert_response(200)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0], app_users_success_pattern(app.id, app_user.id))
    end
    it("successful update for multiple users") do
      app = create_application(:status_id => 3)
      app_user1 = create_app_user(:application => app)
      app_user2 = create_app_user(:application => app)
      license = create_license(:application_id => app.id, :current_data_attributes => ({ :license_count => 2 }))
      license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => app_user1.user_id, :license_id => license.display_id, :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]) }, { :user_id => app_user2.user_id, :license_id => license.display_id }])))
      assert_response(200)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0], app_users_success_pattern(app.id, app_user1.id))
      match_custom_json(actual_response["application_users"][1], app_users_success_pattern(app.id, app_user2.id))
    end
    it("update by passing more than 10 source strings") do
      app = create_application(:status_id => 3)
      app_user = create_app_user(:application => app)
      sources = []
      11.times { |i| (sources << "source_#{i}") }
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => app_user.user_id, :sources => sources }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['application_users'][0]['errors'],
                        [bad_request_error_pattern_with_additional_fields('sources', nil, :'Sources can have maximum of 10 values', http_code: 400, code: :datatype_mismatch)])
      end
    it("update by passing integer as source") do
      app = create_application(:status_id => 3)
      app_user = create_app_user(:application => app)
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => app_user.user_id, :sources => ([1]) }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['application_users'][0]['errors'], [bad_request_error_pattern_with_additional_fields('sources', '[0]', :'It should be of type String', http_code:  400, code: :datatype_mismatch)])
    end
    it("update with sources of non array type") do
      app = create_application(:status_id => 3)
      app_user = create_app_user(:application => app)
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => app_user.user_id, :sources => 1 }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0]["errors"], [bad_request_error_pattern_with_additional_fields("sources", nil, :datatype_mismatch, :http_code => 400, :expected_data_type => (Array), :prepend_msg => :input_received, :given_data_type => (Integer), :code => :datatype_mismatch)])
    end
    it("update with sources containing extra spaces") do
      app = create_application(:status_id => 3)
      app_user = create_app_user(:application => app)
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => app_user.user_id, :sources => (["  source1", "source2  ", "  source3  "]) }])))
      assert_response(200)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0], app_users_success_pattern(app.id, app_user.id))
    end
    it("update by passing source as string which exceeds char limit allowed") do
      app = create_application(:status_id => 3)
      app_user = create_app_user(:application => app)
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => app_user.user_id, :sources => ([("a" * 51)]) }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['application_users'][0]['errors'],
                        [bad_request_error_pattern_with_additional_fields('sources', '[0]', :too_long_too_short,
                                                                          http_code: 400, element_type: 'characters', current_count: 51, min_count: 1, max_count: 50,
                                                                          code: :invalid_value)])
    end
    it("update with sources of empty array") do
      app = create_application(:status_id => 3)
      app_user = create_app_user(:application => app)
      app_user.sources.create(:value => "temporary_source_one")
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => app_user.user_id, :sources => ([]) }])))
      assert_response(200)
      app_user.reload
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0], app_users_success_pattern(app.id, app_user.id))
      expect(app_user.sources).to(be_empty)
    end
    it("update sources with same sources in differentcase") do
      app = create_application(:status_id => 3)
      app_user = create_app_user(:application => app)
      source_names = [("OKTA_" + Time.now.to_i.to_s), ("AZURE_" + Time.now.to_i.to_s)]
      app_user.sources = Cmdb::ApplicationUserSource.create([{ :value => source_names.first.downcase }, { :value => source_names.second.capitalize }])
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => app_user.user_id, :sources => source_names }])))
      assert_response(200)
      app_user.reload
      expect(app_user.sources.size).to(eq(1))
      expect(app_user.sources.first.name).to(eq(source_names.first.downcase))
    end
    it("update users sources with different sources list") do
      app = create_application(:status_id => 3)
      app_user = create_app_user(:application => app)
      source_names = [("Okta_" + Time.now.to_i.to_s), ("AZURE_" + Time.now.to_i.to_s)]
      app_user.sources = Cmdb::ApplicationUserSource.create([{ :value => ("Gsuite" + Time.now.to_i.to_s) }, { :value => ("Direct" + Time.now.to_i.to_s) }])
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => app_user.user_id, :sources => source_names }])))
      assert_response(200)
      app_user.reload
      expect(app_user.sources.size).to(eq(1))
      assert_includes(source_names, app_user.sources.first.name)
    end
    it("update users invalid usage history") do
      stub_private_api
      app = create_application(:status_id => 3)
      app_user = create_app_user(:application => app)
      source_names = [("Okta_" + Time.now.to_i.to_s), ("AZURE_" + Time.now.to_i.to_s)]
      app_user.sources = Cmdb::ApplicationUserSource.create([{ :value => ("Gsuite3" + Time.now.to_i.to_s) }, { :value => ("Direct3" + Time.now.to_i.to_s) }])
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => app_user.user_id, :sources => source_names, :usage_data => (["15/18/47"]) }])))
      assert_response(200)
      app_user.reload
      expect(app_user.usage_data).to(eq(0))
    end
    it("update users update usage failure") do
      stub_private_api
      app = create_application(:status_id => 3)
      app_user = create_app_user(:application => app)
      source_names = [("Okta_" + Time.now.to_i.to_s), ("AZURE_" + Time.now.to_i.to_s)]
      app_user.sources = Cmdb::ApplicationUserSource.create([{ :value => ("Gsuite4" + Time.now.to_i.to_s) }, { :value => ("Direct4" + Time.now.to_i.to_s) }])
      allow(Cmdb::Application).to receive(:last_users_discovery_date).and_raise(ArgumentError.new)
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => app_user.user_id, :sources => source_names, :usage_data => (["15/18/47"]) }])))
      assert_response(200)
    end
    it("update users invalid usage data format") do
      stub_private_api
      app = create_application(:status_id => 3)
      app_user = create_app_user(:application => app)
      app_user.sources = Cmdb::ApplicationUserSource.create([{ :value => ("Gsuite5" + Time.now.to_i.to_s) }, { :value => ("Direct5" + Time.now.to_i.to_s) }])
      errors = [{ :code => "datatype_mismatch", :field => "usage_data", :http_code => 400, :message => "The value provided is of type String.It should be of type Array" }]
      expected_response = construct_app_user_errors(errors)
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => app_user.user_id, :usage_data => "15/18/47" }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      expect(actual_response["application_users"][0]["errors"].first).to(eq(expected_response[0]["error"]))
      errors = [{ :code => "datatype_mismatch", :field => "usage_data", :http_code => 400, :message => "The value provided is of type Null.It should be of type Array" }]
      expected_response = construct_app_user_errors(errors)
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => app_user.user_id, :usage_data => nil }])))
      assert_response(400)
      actual_response = parse_response(response.body)
      expect(actual_response["application_users"][0]["errors"].first).to(eq(expected_response[0]["error"]))
    end
    it("update with single source for user who already have sources") do
      app = create_application(:status_id => 3)
      app_user = create_app_user(:application => app)
      app_user.sources = Cmdb::ApplicationUserSource.create([{ :value => ("OKTA_" + Time.now.to_i.to_s) }, { :value => ("AZURE_" + Time.now.to_i.to_s) }])
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => app_user.user_id, :source => ("GSUITE_" + Time.now.to_i.to_s) }])))
      assert_response(200)
      app_user.reload
      expect(app_user.sources.size).to(eq(1))
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0], app_users_success_pattern(app.id, app_user.id))
    end
    it("update with single source for user who already has the same source") do
      source_name = ("Integration_" + Time.now.to_i.to_s)
      app = create_application(:status_id => 3)
      app_user = create_app_user(:application => app)
      app_user.sources = Cmdb::ApplicationUserSource.create([{ :value => ("OKTA_" + Time.now.to_i.to_s) }, { :value => source_name }])
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => app_user.user_id, :source => source_name }])))
      assert_response(200)
      app_user.reload
      expect(app_user.sources.size).to(eq(1))
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0], app_users_success_pattern(app.id, app_user.id))
    end
    it("update with single source for user who already has the same source in different case") do
      source_name = ("Direct_" + Time.now.to_i.to_s)
      app = create_application(:status_id => 3)
      app_user = create_app_user(:application => app)
      app_user.sources = [Cmdb::ApplicationUserSource.create(:value => source_name)]
      put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => app_user.user_id, :source => source_name.upcase }])))
      assert_response(200)
      app_user.reload
      expect(app_user.sources.size).to(eq(1))
      expect(app_user.sources.first.name).to(eq(source_name))
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0], app_users_success_pattern(app.id, app_user.id))
    end
    it("update with valid additional data for multiple users") do
      app = create_application(:status_id => 3)
      app_user1 = create_app_user(:application => app)
      app_user2 = create_app_user(:application => app)
      update_params = { :application_id => app.id, :application_users => ([{ :user_id => app_user1.user_id, :additional_data => ({ :usage => ([{ :key => "Drive used quota", :value => 20, :metric => "MB" }, { :key => "Gmail used quota", :value => 3, :metric => "GB" }]), :last_sync_date => "2019-10-10T00:00:00Z" }) }, { :user_id => app_user2.user_id, :additional_data => ({ :usage => ([{ :key => "Signed in applications", :value => (["OneDrive", "Outlook", "SharePoint"]) }]), :last_sync_date => "2019-10-10T00:00:00Z" }) }]) }
      post(:update, construct_params(update_params))
      assert_response(200)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["application_users"][0], app_users_success_pattern(app.id, app_user1.id))
      match_custom_json(actual_response["application_users"][1], app_users_success_pattern(app.id, app_user2.id))
    end
    it("update without manage ci privilege") do
      app = create_application(status_id: 3)
      app_user = create_app_user(application: app)
      allow_any_instance_of(ApiApplicationController).to(receive(:api_current_user).and_return(@user))
      put(:update, construct_params(application_id: app.id, application_users: ([{ user_id: app_user.user_id, sources: 1 }])))
      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    end
    it("update without cmdb featue") do
      begin
        (@account.features.cmdb.destroy
        @account.reload
        app = create_application(:status_id => 3)
        app_user = create_app_user(:application => app)
        put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => app_user.user_id }])))
        assert_response(403)
        match_json(request_error_pattern(:require_feature, :feature => "Cmdb")))
      ensure
        @account.features.cmdb.create
      end
    end
    it("update without contract featue") do
      begin
        (@account.features.contract.destroy
        @account.reload
        app = create_application(:status_id => 3)
        app_user = create_app_user(:application => app)
        put(:update, construct_params(:application_id => app.id, :application_users => ([{ :user_id => app_user.user_id, :license_id => 1 }])))
        assert_response(400)
        actual_response = parse_response(response.body)
        expect(actual_response["application_users"][0]["errors"][0]["message"]).to(eq("The contract feature is required to support license_id attribute provided in the request")))
      ensure
        @account.features.contract.create
      end
    end
    it("destroy with single user id") do
      app = create_application
      app_user = create_app_user(:application => app)
      delete(:destroy, controller_params(:application_id => app.id, :user_ids => app_user.user_id.to_s))
      assert_response(204)
      actual_response = parse_response(response.body)
      expected_response = app_users_delete_pattern([app_user.user_id])
      expect(actual_response).to(eq(expected_response))
      expect(app.reload.users_count).to(eq(app.reload.application_users.count))
    end
    it("destroy with multiple user ids") do
      app = create_application
      app_user_array = []
      5.times { (app_user_array << create_app_user(:application => app)) }
      id_array = app_user_array.map(&:user_id)
      app.update_column(:is_synced_to_central, true)
      delete(:destroy, controller_params(:application_id => app.id, :user_ids => id_array.join(",")))
      assert_response(204)
      actual_response = parse_response(response.body)
      expected_response = app_users_delete_pattern(id_array)
      expect(actual_response).to(eq(expected_response))
      expect(app.reload.is_synced_to_central).to(eq(false))
      expect(app.reload.users_count).to(eq(app.reload.application_users.count))
    end
    it("destroy without user ids") do
      app = create_application
      delete(:destroy, controller_params(:application_id => app.id))
      assert_response(400)
      match_json([bad_request_error_pattern("user_ids", :missing_field)])
    end
    it("destroy with id empty") do
      app = create_application
      delete(:destroy, controller_params(:application_id => app.id, :user_ids => ""))
      assert_response(400)
      match_json([bad_request_error_pattern("user_ids", :missing_field)])
    end
    it("destroy with invalid app id") do
      app = create_application
      app_user = create_app_user(:application => app)
      delete(:destroy, controller_params(:application_id => -1, :user_ids => app_user.user_id.to_s))
      assert_response(404)
    end
    it("destroy with invalid user id") do
      app = create_application
      app_user = create_app_user(:application => app)
      invalid_ids = [55555, 44444]
      delete(:destroy, controller_params(:application_id => app.id, :user_ids => invalid_ids.join(",")))
      assert_response(404)
      actual_response = parse_response(response.body)
      expected_response = []
      invalid_ids.each do |invalid_id|
        errors = [{ :app_user_id => invalid_id, :http_code => 404, :code => "invalid_id", :field => "user_ids", :message => ("There is no record matching the id: #{invalid_id}") }]
        expected_response = expected_response.concat(construct_app_user_errors(errors))
      end
      expect(actual_response).to(eq(expected_response))
    end
    it("destroy with valid and invalid user ids") do
      app = create_application
      app_user_array = []
      2.times { (app_user_array << create_app_user(:application => app)) }
      invalid_id = 12345
      id_array = app_user_array.map(&:user_id)
      delete(:destroy, controller_params(:application_id => app.id, :user_ids => id_array.push(invalid_id).join(",")))
      assert_response(207)
      actual_response = parse_response(response.body)
      expected_response = app_users_delete_pattern(app_user_array.map(&:user_id))
      errors = [{ :app_user_id => invalid_id, :http_code => 404, :code => "invalid_id", :field => "user_ids", :message => ("There is no record matching the id: #{invalid_id}") }]
      expected_response = expected_response.concat(construct_app_user_errors(errors))
      expect(actual_response).to(eq(expected_response))
    end
    it("destroy with users exceeding allowed limit") do
      app = create_application
      delete(:destroy, controller_params(:application_id => app.id, :user_ids => (100..300).to_a.join(",")))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_json(:code => "max_app_user", :message => "Users can have maximum of 100 values")
    end
    it("destroy without manage ci privilege") do
      app = create_application
      app_user = create_app_user(application: app)
      allow_any_instance_of(ApiApplicationController).to(receive(:api_current_user).and_return(@user))
      delete(:destroy, controller_params(application_id: app.id, user_ids: app_user.id.to_s))
      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    end
    it("show") do
      app = create_application
      app_user = create_app_user(:application => app)
      get(:show, construct_params(:application_id => app.id, :id => app_user.id))
      assert_response(200)
      match_json(app_users_show_pattern(app_user))
    end
    it("show with invalid app id") do
      app = create_application
      app_user = create_app_user(:application => app)
      get(:show, controller_params(:application_id => -1, :id => app_user.id))
      assert_response(404)
    end
    it("show with invalid user id") do
      app = create_application
      get(:show, controller_params(:application_id => app.id, :id => -1))
      assert_response(404)
    end
    it("show without view ci privilege") do
      app = create_application
      app_user = create_app_user(application: app)
      allow_any_instance_of(ApiApplicationController).to(receive(:api_current_user).and_return(@user))
      get(:show, construct_params(application_id: app.id, id: app_user.id))
      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    end
    it("applications private with invalid user id") do
      stub_private_api
      get(:applications, controller_params(:user_id => 99999999))
      assert_response(404)
    end
    it("applications private with invalid params") do
      stub_private_api
      get(:applications, controller_params(:user_id => User.first.id, :app_status_id => Faker::Number.number(digits: 5).to_i, :per_page => "invalid", :page => "invalid"))
      match_json([bad_request_error_pattern("page", :datatype_mismatch, :expected_data_type => "Positive Integer", :code => :datatype_mismatch), bad_request_error_pattern("per_page", :"It should be a Positive Integer less than or equal to 100", :code => :datatype_mismatch), bad_request_error_pattern("app_status_id", :"It should be one of these values: '1,2,3,4,5,6'", :code => :invalid_value)])
      assert_response(400)
    end
    it("applications without view ci private") do
      begin
        stub_private_api
        app = create_application
        app_user = create_app_user(application: app)
        allow_any_instance_of(User).to receive(:privilege?).with(:view_ci, nil, :options => ({ :workspace_id => nil, :account_level_access => false })).and_return(false)
        expect_any_instance_of(User).to receive(:privilege?).with(:view_ci, nil, :options => ({ :workspace_id => nil, :account_level_access => false })).at_most(:once)
        get(:applications, controller_params(user_id: app_user.id))
        assert_response(403)
        match_json(request_error_pattern(:access_denied))
      ensure

      end
    end
    it("applications private") do
      stub_private_api
      user_apps = []
      2.times do |i|
        app = create_application(:name => ("a*#{i}"))
        (user_apps << create_app_user(:application => app, :user => User.first))
      end
      get(:applications, controller_params(:user_id => User.first.id))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = user_apps_index_pattern(user_apps)
      expect(actual_response["application_users"]).to(eq(expected_response["application_users"]))
      expect(actual_response["meta"]["count"].to_i).to(eq(user_apps.count))
    end
    it("applications with pagination private") do
      stub_private_api
      10.times do
        app = create_application
        create_app_user(:application => app, :user => User.first)
      end
      per_page = 9
      get(:applications, controller_params(:user_id => User.first.id, :per_page => per_page))
      assert_response(200)
      expect((JSON.parse(response.body)["application_users"].count == per_page)).to(be_truthy)
      expect(response.headers["Link"]).to(eq("<http://#{@request.host}/api/v2/users/#{User.first.id}/applications?per_page=#{per_page}&page=2>; rel=\"next\""))
      get(:applications, controller_params(:user_id => User.first.id, :per_page => per_page, :page => 2))
      assert_response(200)
      expect((JSON.parse(response.body)["application_users"].count == 1)).to(be_truthy)
      expect(response.headers["Link"]).to(be_nil)
    end
    it("applications sort default private") do
      stub_private_api
      app1 = create_application(:name => "abc")
      app2 = create_application(:name => "bcd")
      create_app_user(:application => app1, :user => User.first)
      create_app_user(:application => app2, :user => User.first)
      get(:applications, controller_params(:user_id => User.first.id))
      assert_response(200)
      expect((JSON.parse(response.body)["application_users"].count == 2)).to(be_truthy)
      expect((JSON.parse(response.body)["application_users"][0]["app_id"] == app1.id)).to(be_truthy)
      expect((JSON.parse(response.body)["application_users"][1]["app_id"] == app2.id)).to(be_truthy)
    end
    it("applications default app status private") do
      stub_private_api
      app1 = create_application(:status_id => Cmdb::Application::STATUS_CODES.key(:managed))
      app2 = create_application(:status_id => Cmdb::Application::STATUS_CODES.key(:restricted))
      create_app_user(:application => app1, :user => User.first)
      create_app_user(:application => app2, :user => User.first)
      get(:applications, controller_params(:user_id => User.first.id))
      assert_response(200)
      expect((JSON.parse(response.body)["application_users"].count == 1)).to(be_truthy)
      expect((JSON.parse(response.body)["application_users"][0]["app_id"] == app1.id)).to(be_truthy)
    end
    it("applications with different status private") do
      stub_private_api
      app_arr = []
      2.times do
        app = create_application(:status_id => Cmdb::Application::STATUS_CODES.key(:restricted))
        create_app_user(:application => app, :user => User.first)
        (app_arr << app)
      end
      get(:applications, controller_params(:user_id => User.first.id, :app_status_id => Cmdb::Application::STATUS_CODES.key(:restricted)))
      assert_response(200)
      expect((JSON.parse(response.body)["application_users"].count == 2)).to(be_truthy)
      assert_includes(app_arr.map(&:id), JSON.parse(response.body)["application_users"][0]["app_id"])
      assert_includes(app_arr.map(&:id), JSON.parse(response.body)["application_users"][1]["app_id"])
    end
    context 'when Software user search flag is enabled' do
      before do
        stub_private_api
        @account.enable_service_writes
        @app = create_application
        @user_arr = []
        5.times do
          user = add_new_user(@account)
          app_user = create_app_user(application: @app, user: user)
          (@user_arr << app_user)
        end
        allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(Search::Utils.wrap_paginate(@user_arr, 1, 0, 1)))
      end
      it('should search based on the search_term - user name and emails ') do
        get(:index, controller_params(page:1 , per_page:20, application_id: @app.id, search_term: @user_arr.first.user.name))
        assert_response(200)
      end

      it('should search by user emails ') do
       get(:index, controller_params(page:1 , per_page:20, application_id: @app.id, search_term: @user_arr.first.user.email))
       assert_response(200)
     end

    end
    context 'when Software user search flag is disabled' do
      before do
        stub_private_api
        @account.enable_service_writes
        @app = create_application
      end
      it('should not search by user name') do
        get(:index, controller_params(page:1 , per_page:20, application_id: @app.id, search_term: 'sample'))
        assert_response(200)
        actual_response = parse_response(response.body)
        expect(actual_response['application_users'].size).to(eq(0))
      end

      it('should not search by user emails ') do
        get(:index, controller_params(page:1 , per_page:20, application_id: @app.id, search_term: 'sample'))
        assert_response(200)
        actual_response = parse_response(response.body)
        expect(actual_response['application_users'].size).to(eq(0))
      end
    end

    after do
      if @account.features_included?(:saas_app_management) then
        @account.features.saas_app_management.destroy
      end
      Cmdb::Application.destroy_all
      Cmdb::ApplicationSource.destroy_all
      Cmdb::ApplicationUserSource.destroy_all
    end
  end
end
