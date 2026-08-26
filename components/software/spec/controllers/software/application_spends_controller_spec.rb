require_relative '../../spec_helper'

module Software
  RSpec.describe ApplicationSpendsController, type: :controller, v2_controller: true do
    routes { Software::Engine.routes }
    include(ResponseFormatHelper)
    include(Software::ApplicationsTestHelper)
    include(Software::ApplicationSpendsTestHelper)
    include(JsonPattern)
    before do
      setup
      common_setup
    end
    def common_setup
      Cmdb::Expense.delete_all
      test_role = create_role(privilege_list: %w[view_alerts])
      ws_info = {
        workspace_info: [
          { workspace_id: Workspace.primary_workspace.display_id, observer_of: [], roles: [{ role_id: test_role.id }] }
        ]
      }
      @user = add_test_esm_agent(@account, ws_info)
    end
    it("index without app spends") do
      app = create_application
      get(:index, controller_params(:application_id => app.id))
      assert_response(200)
      match_json(app_spends_index_pattern([]))
    end
    it("index with app spends") do
      app = create_application
      app_spend_array = []
      10.times { (app_spend_array << create_app_spend(:application => app)) }
      get(:index, controller_params(:application_id => app.id))
      assert_response(200)
      match_json(app_spends_index_pattern(app_spend_array))
    end
    it("index with invalid app id") do
      get(:index, controller_params(:application_id => -1))
      assert_response(404)
    end
    it("index with link header") do
      app = create_application
      app_spend_array = []
      10.times { (app_spend_array << create_app_spend(:application => app)) }
      per_page = 9
      get(:index, controller_params(:application_id => app.id, :per_page => per_page))
      assert_response(200)
      expect((JSON.parse(response.body)["spends"].count == per_page)).to(be_truthy)
      expect(response.headers["Link"]).to(eq("<http://#{@request.host}/api/v2/applications/#{app.id}/spends?per_page=#{per_page}&page=2>; rel=\"next\""))
      get(:index, controller_params(:application_id => app.id, :per_page => per_page, :page => 2))
      assert_response(200)
      expect((JSON.parse(response.body)["spends"].count == 1)).to(be_truthy)
      expect(response.headers["Link"]).to(be_nil)
    end
    it("index without privilege") do
      app = create_application
      allow_any_instance_of(ApiApplicationController).to(receive(:api_current_user).and_return(@user))
      get(:index, controller_params(application_id: app.id))
      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    end
    Software::ApplicationSpendConstants::APP_SPEND_ORDER_BY.each do |order_by_field|
      define_method("test_index_for_sort_by_#{order_by_field}") do
        app = create_application
        app_spend_array = []
        5.times { create_app_spend(:application => app) }
        params_hash = { :application_id => app.id, :order_by => ("#{order_by_field}"), :order_type => "asc" }
        get(:index, controller_params(params_hash))
        params_hash[:order_by] = (Software::ApplicationSpendConstants::API_FIELD_MAPPING.key(order_by_field.to_sym) or order_by_field)
        app_spend_array = Cmdb::Expense.where(:item_type => Cmdb::Expense::ITEM_TYPES[:cmdb_application], :item_id => app.id).order("#{params_hash[:order_by]} #{params_hash[:order_type]}")
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = app_spends_index_pattern(app_spend_array)
        expect(actual_response).to(eq(expected_response))
      end
    end
    it("show") do
      app = create_application
      spend = create_app_spend(:application => app)
      get(:show, controller_params(:application_id => app.id, :id => spend.id))
      assert_response(200)
      match_json(app_spend_pattern(spend))
    end
    it("show with invalid app id") do
      app = create_application
      spend = create_app_spend(:application => app)
      get(:show, controller_params(:application_id => -1, :id => spend.id))
      assert_response(404)
    end
    it("show with invalid spend id") do
      app = create_application
      get(:show, controller_params(:application_id => app.id, :id => -1))
      assert_response(404)
    end
    it("show without privilege") do
      app = create_application
      spend = create_app_spend(application: app)
      allow_any_instance_of(ApiApplicationController).to(receive(:api_current_user).and_return(@user))
      get(:show, controller_params(application_id: app.id, id: spend.id))
      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    end
    it("create with valid params") do
      app = create_application
      spend_params = { :application_id => app.id, :amount => rand((100.01..999.99)), :payment_date => (Time.now - rand(100).days).utc.iso8601, :description => Faker::Lorem.characters(number: 15) }
      post(:create, construct_params(spend_params))
      assert_response(201)
      expect(app.spends).not_to be_empty
      spend = app.spends.first
      match_json(app_spend_pattern(spend))
    end
    it("create with invalid app id") do
      spend_params = { :application_id => -1, :amount => rand((100.01..999.99)) }
      post(:create, construct_params(spend_params))
      assert_response(404)
    end
    it("create without amount") do
      app = create_application
      spend_params = { :application_id => app.id }
      post(:create, construct_params(spend_params))
      assert_response(400)
      match_json([bad_request_error_pattern("amount", :missing_field)])
    end
    it("create with negative amount") do
      app = create_application
      spend_params = { :application_id => app.id, :amount => -75.5 }
      post(:create, construct_params(spend_params))
      assert_response(400)
      match_json([bad_request_error_pattern("amount", "", :prepend_msg => "It should be a Positive Number less than or equal to 99999999.99")])
    end
    it("create exceeding max amount") do
      app = create_application
      spend_params = { :application_id => app.id, :amount => 1000000000 }
      post(:create, construct_params(spend_params))
      assert_response(400)
      match_json([bad_request_error_pattern("amount", "", :prepend_msg => "It should be a Positive Number less than or equal to 99999999.99")])
    end
    it("create with amount in string") do
      app = create_application
      spend_params = { :application_id => app.id, :amount => "75.50", :payment_date => (Time.now - rand(100).days).utc.iso8601, :description => Faker::Lorem.characters(number: 15) }
      post(:create, construct_params(spend_params))
      assert_response(400)
      bad_request_error_pattern("amount", :max_number_exceeded, :max_value => (Cmdb::CmdbConstants::MAX_DECIMAL_VAL))
    end
    it("create with invalid params") do
      app = create_application
      spend_params = { :application_id => app.id, :amount => -75.5, :invalid_param => "abcd" }
      post(:create, construct_params(spend_params))
      assert_response(400)
      match_json([bad_request_error_pattern("invalid_param", :invalid_field)])
    end
    it("create without privilege") do
      app = create_application
      allow_any_instance_of(ApiApplicationController).to(receive(:api_current_user).and_return(@user))
      spend_params = { application_id: app.id, amount: 10.0 }
      post(:create, construct_params(spend_params))
      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    end
    it("update with valid params") do
      app = create_application
      spend = create_app_spend(:application => app)
      spend_params = { :application_id => app.id, :id => spend.id, :amount => rand((100.01..999.99)), :description => Faker::Lorem.characters(number: 15) }
      put(:update, construct_params(spend_params))
      assert_response(200)
      spend.reload
      match_json(app_spend_pattern(spend))
    end
    it("update without amount") do
      app = create_application
      spend = create_app_spend(:application => app)
      spend_params = { :application_id => app.id, :id => spend.id, :description => Faker::Lorem.characters(number: 15) }
      put(:update, construct_params(spend_params))
      assert_response(200)
      spend.reload
      match_json(app_spend_pattern(spend))
    end
    it("update with invalid params") do
      app = create_application
      spend = create_app_spend(:application => app)
      spend_params = { :application_id => app.id, :id => spend.id, :amount => 75.5, :invalid_param => "abcd" }
      put(:update, construct_params(spend_params))
      assert_response(400)
      match_json([bad_request_error_pattern("invalid_param", :invalid_field)])
    end
    it("update with invalid app id") do
      app = create_application
      spend = create_app_spend(:application => app)
      spend_params = { :application_id => -1, :id => spend.id, :amount => rand((100.01..999.99)) }
      put(:update, construct_params(spend_params))
      assert_response(404)
    end
    it("update with invalid spend id") do
      app = create_application
      spend_params = { :application_id => app.id, :id => -1, :amount => rand((100.01..999.99)) }
      put(:update, construct_params(spend_params))
      assert_response(404)
    end
    it("update with negative amount") do
      app = create_application
      spend = create_app_spend(:application => app)
      spend_params = { :application_id => app.id, :id => spend.id, :amount => -75.5 }
      put(:update, construct_params(spend_params))
      assert_response(400)
      match_json([bad_request_error_pattern("amount", "", :prepend_msg => "It should be a Positive Number less than or equal to 99999999.99")])
    end
    it("update without privilege") do
      app = create_application
      spend = create_app_spend(application: app)
      allow_any_instance_of(ApiApplicationController).to(receive(:api_current_user).and_return(@user))
      spend_params = { application_id: app.id, id: spend.id, amount: 10.0 }
      put(:update, construct_params(spend_params))
      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    end
    it("destroy") do
      app = create_application
      spend = create_app_spend(:application => app)
      delete(:destroy, controller_params(:application_id => app.id, :id => spend.id))
      assert_response(204)
      expect(app.spends.find_by(:id => spend.id)).to(be_nil)
    end
    it("destroy with invalid app id") do
      app = create_application
      spend = create_app_spend(:application => app)
      delete(:destroy, controller_params(:application_id => -1, :id => spend.id))
      assert_response(404)
    end
    it("destroy with invalid spend id") do
      app = create_application
      delete(:destroy, controller_params(:application_id => app.id, :id => -1))
      assert_response(404)
    end
    it("destroy without privilege") do
      begin
        app = create_application
        spend = create_app_spend(:application => app)
        allow_any_instance_of(ApiApplicationController).to(receive(:api_current_user).and_return(@user))
        delete(:destroy, controller_params(:application_id => app.id, :id => spend.id))
        assert_response(403)
        match_json(request_error_pattern(:access_denied))
      ensure
        expect(app.spends).not_to be_empty
      end
    end
    after do
      Cmdb::Application.delete_all
      Cmdb::Expense.delete_all
      Itil::Vendor.delete_all
      Cmdb::ApplicationCategory.delete_all
    end
  end
end
