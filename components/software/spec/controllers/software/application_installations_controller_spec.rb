require_relative '../../spec_helper'

module Software
  RSpec.describe ApplicationInstallationsController, type: :controller, v2_controller: true do
    routes { Software::Engine.routes }
    include(Software::ApplicationsTestHelper)
    include(Software::ApplicationInstallationsTestHelper)
    include(JsonPattern)
    before { setup }
    it("create successfully with all params") do
      app = create_application(application_type: Cmdb::Application::APP_TYPES.key(:desktop))
      asset = create_config_item(:ci_type_id => @account.ci_types.computer.id)
      installation_params = { :application_id => app.id, :installation_machine_id => asset.display_id, :installation_date => (Time.now - rand(100).days).utc.iso8601, :installation_path => Faker::Lorem.characters(number: 15), :version => Faker::Lorem.characters(number: 15) }
      post(:create, construct_params(installation_params))
      assert_response(201)
      expect(app.installed_machines).not_to be_empty
      installation = app.application_installations.first
      expect(installation.installed_date).to(eq(installation_params[:installation_date].to_date.to_datetime))
      match_json(installations_pattern_public_show(installation))
      expect(app.reload.installations_count).to(eq(app.reload.application_installations.count))
    end
    it("create for invalid application") do
      asset = create_config_item(:ci_type_id => @account.ci_types.computer.id)
      installation_params = { :application_id => -1, :installation_machine_id => asset.display_id }
      post(:create, construct_params(installation_params))
      assert_response(404)
    end
    it("create without asset id") do
      app = create_application
      installation_params = { :application_id => app.id }
      post(:create, construct_params(installation_params))
      assert_response(400)
      match_json([bad_request_error_pattern("installation_machine_id", :missing_field)])
    end
    it("create with invalid param") do
      app = create_application
      asset = create_config_item(:ci_type_id => @account.ci_types.computer.id)
      installation_params = { :application_id => app.id, :installation_machine_id => asset.display_id, :invalid_param => "abc" }
      post(:create, construct_params(installation_params))
      assert_response(400)
      match_json([bad_request_error_pattern("invalid_param", :invalid_field)])
    end
    it("create with invalid asset id") do
      app = create_application
      rand_id = 12345
      installation_params = { :application_id => app.id, :installation_machine_id => rand_id }
      post(:create, construct_params(installation_params))
      assert_response(400)
      match_json([bad_request_error_pattern('installation_machine_id', 'Either you do not have access to the item or it does not exist'), bad_request_error_pattern('application_type', 'Operation is not supported for the given application type')])
    end
    it("create with non computer asset") do
      app = create_application
      asset = create_config_item(:ci_type_id => @account.ci_types.hardware.id)
      installation_params = { :application_id => app.id, :installation_machine_id => asset.display_id }
      post(:create, construct_params(installation_params))
      assert_response(400)
      match_json([bad_request_error_pattern('installation_machine_id', asset.display_id.to_s, code: :invalid_value, prepend_msg: 'The asset which corresponds to this ID: ', append_msg: ' is not a computer ,virtual machine or host asset'), bad_request_error_pattern('application_type', 'Operation is not supported for the given application type')])
    end
    it("create with deleted asset") do
      app = create_application
      asset = create_config_item(:ci_type_id => @account.ci_types.computer.id, :deleted => true)
      installation_params = { :application_id => app.id, :installation_machine_id => asset.id }
      post(:create, construct_params(installation_params))
      assert_response(400)
      match_json([bad_request_error_pattern('installation_machine_id', 'Either you do not have access to the item or it does not exist'), bad_request_error_pattern('application_type', 'Operation is not supported for the given application type')])
    end
    it("create with string longer than 255 chars") do
      app = create_application
      asset = create_config_item(:ci_type_id => @account.ci_types.computer.id)
      long_string = ("a" * 300)
      installation_params = { :application_id => app.id, :installation_machine_id => asset.display_id, :installation_path => long_string }
      post(:create, construct_params(installation_params))
      assert_response(400)
      match_json([bad_request_error_pattern("installation_path", :too_long, :element_type => "characters", :current_count => long_string.length, :max_count => (ApiConstants::MAX_LENGTH_STRING))])
    end
    it("create with existing installation") do
      app = create_application(application_type: Cmdb::Application::APP_TYPES.key(:desktop))
      asset = create_config_item(:ci_type_id => @account.ci_types.computer.id)
      create_installation(:config_item => asset, :application => app)
      installation_params = { :application_id => app.id, :installation_machine_id => asset.display_id }
      post(:create, construct_params(installation_params))
      assert_response(400)
      match_json([bad_request_error_pattern(:base, :"Installation is already present.", :code => :application_installation_present)])
    end
    it("create to check if source set to user") do
      app = create_application(application_type: Cmdb::Application::APP_TYPES.key(:desktop))
      asset = create_config_item(:ci_type_id => @account.ci_types.computer.id)
      installation_params = { :application_id => app.id, :installation_machine_id => asset.display_id }
      post(:create, construct_params(installation_params))
      assert_response(201)
      expect(app.installed_machines).not_to be_empty
      installation = app.application_installations.first
      match_json(installations_pattern_public_show(installation))
      expect(Cmdb::ApplicationInstallation::SOURCE[:user]).to(eq(installation.source))
    end
    it("create without manage ci privilege") do
      test_role = create_role(privilege_list: %w[view_alerts])
      ws_info = {
        workspace_info: [
          { workspace_id: Workspace.primary_workspace.display_id, observer_of: [], roles: [{ role_id: test_role.id }] }
        ]
      }
      @user = add_test_esm_agent(@account, ws_info)
      allow_any_instance_of(ApiApplicationController).to(receive(:api_current_user).and_return(@user))
      app = create_application
      asset = create_config_item(ci_type_id: @account.ci_types.computer.id)
      installation_params = {application_id: app.id, installation_machine_id: asset.display_id }
      post(:create, construct_params(installation_params))
      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    end
    it("applications") do
      ci = create_config_item(:ci_type_id => @account.ci_types.computer.id)
      create_installation(:config_item => ci)
      get(:applications, controller_params(:asset_id => ci.display_id))
      assert_response(200)
    end
    it("applications for pagination with diff page size") do
      ci = create_config_item(:ci_type_id => @account.ci_types.computer.id)
      app_instl_arr = []
      (1..11).each { (app_instl_arr << create_installation(:config_item => ci)) }
      per_page = 5
      [1, 2].each do |page_num|
        get(:applications, controller_params(:asset_id => ci.display_id, :page => page_num, :per_page => per_page, :order_by => "created_at", :order_type => "asc"))
        assert_response(200)
        actual_response = parse_response(response.body)
        expect(actual_response["applications"].first["id"]).to(eq(app_instl_arr[((page_num - 1) * per_page)].id))
        expect(actual_response["applications"].last["id"]).to(eq(app_instl_arr[((page_num * per_page) - 1)].id))
      end
    end
    it("applications for pagination with invalid args") do
      ci = create_config_item(:ci_type_id => @account.ci_types.computer.id)
      instl = create_installation
      get(:applications, controller_params(:asset_id => ci.display_id, :per_page => "invalid", :page => "invalid"))
      match_json([bad_request_error_pattern("page", :datatype_mismatch, :expected_data_type => "Positive Integer", :code => :invalid_value), bad_request_error_pattern("per_page", :per_page_invalid, :max_value => 100, :code => :invalid_value)])
      assert_response(400)
    end
    it("applications for pagination with invalid field") do
      instl = create_installation
      get(:applications, controller_params(:invalid => "invalid", :asset_id => instl.config_item_id))
      match_json([bad_request_error_pattern("invalid", :invalid_field)])
      assert_response(400)
    end
    it("applications for total count") do
      ci = create_config_item(:ci_type_id => @account.ci_types.computer.id)
      app_instl_array = []
      (1..5).to_a.each do
        (app_instl_array << create_installation(:config_item => ci))
      end
      get(:applications, controller_params(:version => "private", :asset_id => ci.display_id))
      assert_response(200)
      expect(response.headers["X-Total-Count"].to_i).to(eq(app_instl_array.size))
    end
    it("applications for sideloads") do
      ci = create_config_item(:ci_type_id => @account.ci_types.computer.id)
      app_instl_array = []
      (1..3).to_a.each do
        (app_instl_array << create_installation(:config_item => ci))
      end
      get(:applications, controller_params(:asset_id => ci.display_id, :order_by => "created_at", :order_type => "asc", :include => "app"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = app_installations_pattern("applications", app_instl_array, ["app"])
      expect(actual_response).to(eq(expected_response))
    end
    it("applications for sideloads with invalid args") do
      ci = create_config_item(:ci_type_id => @account.ci_types.computer.id)
      get(:applications, controller_params(:asset_id => ci.display_id, :include => "invalid"))
      assert_response(400)
      sideloads = Software::AppInstallationConstants::APPLICATIONS_SIDE_LOADING
      match_json([bad_request_error_pattern("include", :not_included, :list => sideloads.join(", "))])
    end
    it("applications for sort") do
      ci = create_config_item(:ci_type_id => @account.ci_types.computer.id)
      app_instl_array = []
      (1..3).each do |n|
        app = create_application(name: ("#{n}_app"), status_id: n, application_type: Cmdb::Application::APP_TYPES.key(:desktop))
        date_val = Time.zone.now + (n * 10).days
        (app_instl_array << create_installation(:application => app, :config_item => ci, :app_version => ("#{n}.1.11"), :installed_date => date_val))
      end
      expected_response = app_installations_pattern("applications", app_instl_array)
      get(:applications, controller_params(:asset_id => ci.display_id, :order_by => "status", :order_type => "asc"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response["applications"].first["id"]).to(eq(expected_response["applications"].first["id"]))
      @controller.instance_variable_set(:@join_needed, nil)
      get(:applications, controller_params(:asset_id => ci.display_id, :order_by => "status", :order_type => "desc"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response["applications"].first["id"]).to(eq(expected_response["applications"].last["id"]))
      @controller.instance_variable_set(:@join_needed, nil)
      get(:applications, controller_params(:asset_id => ci.display_id, :order_by => "version", :order_type => "asc"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response["applications"].first["id"]).to(eq(expected_response["applications"].first["id"]))
      @controller.instance_variable_set(:@join_needed, nil)
      get(:applications, controller_params(:asset_id => ci.display_id, :order_by => "version", :order_type => "desc"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response["applications"].first["id"]).to(eq(expected_response["applications"].last["id"]))
      @controller.instance_variable_set(:@join_needed, nil)
      get(:applications, controller_params(:asset_id => ci.display_id, :order_by => "app", :order_type => "asc"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response["applications"].first["id"]).to(eq(expected_response["applications"].first["id"]))
      @controller.instance_variable_set(:@join_needed, nil)
      get(:applications, controller_params(:asset_id => ci.display_id, :order_by => "app", :order_type => "desc"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response["applications"].first["id"]).to(eq(expected_response["applications"].last["id"]))
      @controller.instance_variable_set(:@join_needed, nil)
      get(:applications, controller_params(:asset_id => ci.display_id, :order_by => "installed_date", :order_type => "asc"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response["applications"].first["id"]).to(eq(expected_response["applications"].first["id"]))
      @controller.instance_variable_set(:@join_needed, nil)
      get(:applications, controller_params(:asset_id => ci.display_id, :order_by => "installed_date", :order_type => "desc"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response["applications"].first["id"]).to(eq(expected_response["applications"].last["id"]))
    end
    it("applications for sort with invalid args") do
      ci = create_config_item(:ci_type_id => @account.ci_types.computer.id)
      get(:applications, controller_params(:order_by => "invalid_column", :order_type => "invalid", :asset_id => ci.display_id))
      match_json([bad_request_error_pattern('order_by', :not_included, list: Software::AppInstallationConstants::APPLICATIONS_ORDER_BY.join(',')), bad_request_error_pattern('order_type', :not_included, list: ApiConstants::ORDER_TYPE.map { |ord_typ| ord_typ.to_s }.uniq.join(','))])
    end
    it("applications for search") do
      ci = create_config_item(:ci_type_id => @account.ci_types.computer.id)
      app_instl_array = []
      (1..3).each do |n|
        app = create_application(:name => ("app_#{n}"), :status_id => n)
        (app_instl_array << create_installation(:application => app, :config_item => ci, :app_version => ("#{n}.1.11")))
      end
      expected_response = app_installations_pattern("applications", app_instl_array)
      get(:applications, controller_params(:asset_id => ci.display_id, :search_term => "app", :order_by => "version", :order_type => "asc"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response).to(eq(expected_response))
    end
    it("applications for search with unavailable search term") do
      ci = create_config_item(:ci_type_id => @account.ci_types.computer.id)
      app_instl_array = []
      (1..3).each do |n|
        app = create_application(:name => ("app_#{n}"), :status_id => n)
        (app_instl_array << create_installation(:application => app, :config_item => ci, :app_version => ("#{n}.1.11")))
      end
      expected_response = app_installations_pattern("applications")
      get(:applications, controller_params(:asset_id => ci.display_id, :search_term => "dummy", :order_by => "version", :order_type => "asc"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response).to(eq(expected_response))
    end
    it("applications for search with less than 3 chars") do
      ci = create_config_item(:ci_type_id => @account.ci_types.computer.id)
      search_string = "ap"
      get(:applications, controller_params(:asset_id => ci.display_id, :search_term => search_string, :order_by => "version", :order_type => "asc"))
      assert_response(400)
      match_json([bad_request_error_pattern("search_term", :too_long_too_short, :element_type => "characters", :current_count => search_string.length, :min_count => (Software::AppInstallationConstants::MIN_LENGTH_STRING), :max_count => (ApiConstants::MAX_LENGTH_STRING))])
    end
    it("applications for search with more than 255 chars") do
      ci = create_config_item(:ci_type_id => @account.ci_types.computer.id)
      search_string = ("a" * 256)
      get(:applications, controller_params(:asset_id => ci.display_id, :search_term => search_string, :order_by => "version", :order_type => "asc"))
      assert_response(400)
      match_json([bad_request_error_pattern("search_term", :too_long_too_short, :element_type => "characters", :current_count => search_string.length, :min_count => (Software::AppInstallationConstants::MIN_LENGTH_STRING), :max_count => (ApiConstants::MAX_LENGTH_STRING))])
    end
    it("destroy with single device id") do
      app = create_application
      installation = create_installation(:application => app)
      delete(:destroy, controller_params(:application_id => app.id, :device_ids => installation.config_item.display_id))
      assert_response(204)
      actual_response = parse_response(response.body)
      expected_response = bulk_delete_pattern([installation.config_item.display_id])
      expect(actual_response).to(eq(expected_response))
      expect(app.reload.installations_count).to(eq(app.reload.application_installations.count))
    end
    it("destroy with multiple device ids") do
      installations, device_ids = [], []
      app = create_application
      5.times { (installations << create_installation(:application => app)) }
      app.update_column(:is_synced_to_central, true)
      installations.each { |inst| (device_ids << inst.config_item.display_id) }
      delete(:destroy, controller_params(:application_id => app.id, :device_ids => device_ids.join(",")))
      assert_response(204)
      actual_response = parse_response(response.body)
      expected_response = bulk_delete_pattern(device_ids)
      expect(actual_response).to(match_array(expected_response))
      expect(app.reload.is_synced_to_central).to(eq(false))
      expect(app.reload.installations_count).to(eq(app.reload.application_installations.count))
    end
    it("destroy without device ids") do
      app = create_application
      delete(:destroy, controller_params(:application_id => app.id))
      assert_response(400)
      match_json([bad_request_error_pattern("device_ids", :missing_field)])
    end
    it("destroy with invalid device ids") do
      app = create_application
      installation = create_installation(:application => app)
      some_invalid_device_ids = [55555, 44444]
      delete(:destroy, controller_params(:application_id => app.id, :device_ids => some_invalid_device_ids.join(",")))
      assert_response(404)
      actual_response = parse_response(response.body)
      expected_response = []
      some_invalid_device_ids.each do |invalid_device_id|
        errors = [{ :id => invalid_device_id, :http_code => 404, :code => "invalid_id", :field => "device_ids", :message => ("There is no record matching the id: #{invalid_device_id}") }]
        expected_response.concat(construct_bulk_errors(errors))
      end
      expect(actual_response).to(eq(expected_response))
    end
    it("destroy with ids empty") do
      app = create_application
      delete(:destroy, controller_params(:application_id => app.id, :device_ids => ""))
      assert_response(400)
      match_json([bad_request_error_pattern("device_ids", :missing_field)])
    end
    it("destroy with invalid app id") do
      app = create_application
      installation = create_installation(:application => app)
      delete(:destroy, controller_params(:application_id => -1, :device_ids => installation.config_item_id.to_s))
      assert_response(404)
    end
    it("destroy with string in device ids") do
      app = create_application
      installation = create_installation(:application => app)
      device_ids = ["hi", installation.config_item.display_id]
      delete(:destroy, controller_params(:application_id => app.id, :device_ids => device_ids.join(",")))
      assert_response(207)
      actual_response = parse_response(response.body)
      expected_response = bulk_delete_pattern([installation.config_item.display_id])
      errors = [{ :id => 0, :http_code => 404, :code => "invalid_id", :field => "device_ids", :message => "There is no record matching the id: 0" }]
      expected_response.concat(construct_bulk_errors(errors))
      expect(actual_response).to(eq(expected_response))
    end
    it("destroy with valid and invalid device ids") do
      installations, device_ids = [], []
      app = create_application
      2.times { (installations << create_installation(:application => app)) }
      invalid_device_id = 12345
      installations.each { |inst| (device_ids << inst.config_item.display_id) }
      delete(:destroy, controller_params(:application_id => app.id, :device_ids => device_ids.dup.push(invalid_device_id).join(",")))
      assert_response(207)
      actual_response = parse_response(response.body)
      expected_response = bulk_delete_pattern(device_ids)
      errors = [{ :id => invalid_device_id, :http_code => 404, :code => "invalid_id", :field => "device_ids", :message => ("There is no record matching the id: #{invalid_device_id}") }]
      expected_response.concat(construct_bulk_errors(errors))
      expect(actual_response).to(eq(expected_response))
    end
    it("destroy with device ids exceeding allowed limit") do
      app = create_application
      delete(:destroy, controller_params(:application_id => app.id, :device_ids => (100..300).to_a.join(",")))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_json(:code => "max_installation", :message => "Atmost 100 Installations can only be deleted")
    end
    it("destroy without manage ci privilege") do
      test_role = create_role(privilege_list: %w[view_alerts])
      ws_info = {
        workspace_info: [
          { workspace_id: Workspace.primary_workspace.display_id, observer_of: [], roles: [{ role_id: test_role.id }] }
        ]
      }
      @user = add_test_esm_agent(@account, ws_info)
      allow_any_instance_of(ApiApplicationController).to(receive(:api_current_user).and_return(@user))
      app = create_application
      installation = create_installation(application: app)
      delete(:destroy, controller_params(application_id: app.id, device_ids: installation.config_item_id.to_s))
      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    end
    it("destroy without cmdb featue") do
      begin
        (@account.features.cmdb.destroy
        @account.reload
        app = create_application
        installation = create_installation(:application => app)
        delete(:destroy, controller_params(:application_id => app.id, :device_ids => installation.config_item_id.to_s))
        assert_response(403)
        match_json(request_error_pattern(:require_feature, :feature => "Cmdb")))
      ensure
        (@account.features.cmdb.create
        @account.reload)
      end
    end
    it('should not allow installation for saas application typ') do
      app = create_application
      asset = create_config_item(ci_type_id: @account.ci_types.computer.id)
      installation_params = { application_id: app.id, installation_machine_id: asset.display_id, installation_date: (Time.current - rand(100).days).utc.iso8601, installation_path: Faker::Lorem.characters(number: 15), version: Faker::Lorem.characters(number: 15) }
      post(:create, construct_params(installation_params))
      assert_response(400)
      match_json([bad_request_error_pattern('application_type', 'Operation is not supported for the given application type')])
    end
    after do
      BaseRedis.del(Itil::RedisKeys::CMDB_APP_SYNC_ACCOUNTS)
      Cmdb::ConfigItem.destroy_all
      Cmdb::Application.destroy_all
      Cmdb::ApplicationCategory.destroy_all
      Itil::Product.destroy_all
      Itil::Department.destroy_all
    end
  end
end
