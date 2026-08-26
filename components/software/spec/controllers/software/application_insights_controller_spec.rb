require_relative '../../spec_helper'

module Software
  RSpec.describe ApplicationInsightsController, type: :controller, v2_controller: true do
    routes { Software::Engine.routes }
    include(Software::ApplicationsTestHelper)
    include(Contract::ContractsTestHelper)
    include(Software::ApplicationUsersTestHelper)
    include(Software::ApplicationInsightsTestHelper)
    include(JsonPattern)
    before do
      setup
    end
    before_all do
      @account.features.contract.create
      @account.features.saas_app_management.create
      software_form_setup
    end

    def software_form_setup
      @account.cmdb_application_form.destroy if @account.cmdb_application_form
      sam_form = @account.build_cmdb_application_form(name: 'Default Software Form'.freeze, fields: Itil::SoftwareDefaultFields.get_default_fields)
      sam_form.module_id = 3
      sam_form.save!
    end
    it("index without saas sam") do
      begin
        (@account.features.saas_app_management.destroy
        @account.reload
        get(:index, controller_params(:type => :compliances))
        assert_response(403)
        match_json(request_error_pattern(:require_feature, :feature => "Cmdb,Saas App Management")))
      ensure
        @account.features.saas_app_management.create
        stub_public_api
      end
    end
    it("index without type specified") do
      get(:index, controller_params)
      assert_response(400)
      match_json([bad_request_error_pattern("type", :missing_field)])
    end
    it("index invalid type") do
      get(:index, controller_params(:type => :invalid_type))
      assert_response(400)
      match_json([bad_request_error_pattern(:type, :"It should be one of these values: '#{Software::ApplicationInsightConstants::INSIGHT_TYPES.values.join(",")}'", :code => :invalid_value)])
    end
    it("index no application") do
      get(:index, controller_params(:type => :compliances))
      assert_response(200)
      expect([]).to(eq(parse_response(response.body)["insights"]))
    end
    it("index with application without app users") do
      create_application
      get(:index, controller_params(:type => :compliances))
      assert_response(200)
      expect([]).to(eq(parse_response(response.body)["insights"]))
    end
    it("index with application with no deleted app users") do
      app = create_application
      create_app_user(:application => app)
      get(:index, controller_params(:type => :compliances))
      assert_response(200)
      expect([]).to(eq(parse_response(response.body)["insights"]))
    end
    it("index with application with deleted app users without license") do
      app = create_application
      user = add_new_user(@account, :deleted => true)
      create_app_user(:application => app, :user => user)
      get(:index, controller_params(:type => :compliances))
      assert_response(200)
      expect(construct_insight_index([app], nil, nil, 1, "compliances", "user_deactivated", 0)).to(eq(parse_response(response.body)))
    end
    it("index with application with deleted app user with license") do
      app = create_application
      user = add_new_user(@account, :deleted => true)
      create_app_user(:application => app, :user => user)
      license_count = 10
      contract = create_license(:contract_type => Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], :application_id => app.id, :current_data_attributes => ({ :license_count => license_count }))
      contract_renewal = contract.renewals.first
      contract_renewal.update_columns(:status => Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      license_cost = contract.renewals.first.renewal_items.first.cost
      get(:index, controller_params(:type => :compliances))
      assert_response(200)
      expect(construct_insight_index([app], [license_cost], license_count, 1, "compliances", "user_deactivated", 0)).to(eq(parse_response(response.body)))
    end
    it("index with application with deleted app user with license without app category") do
      app = create_application
      app.application_category.destroy
      app.reload
      user = add_new_user(@account, :deleted => true)
      create_app_user(:application => app, :user => user)
      license_count = 10
      contract = create_license(:contract_type => Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], :application_id => app.id, :current_data_attributes => ({ :license_count => license_count }))
      contract_renewal = contract.renewals.first
      contract_renewal.update_columns(:status => Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      license_cost = contract.renewals.first.renewal_items.first.cost
      get(:index, controller_params(:type => :compliances))
      assert_response(200)
      expect(construct_insight_index([app], [license_cost], license_count, 1, "compliances", "user_deactivated", 0)).to(eq(parse_response(response.body)))
    end
    it("index with application with deleted app user with license private") do
      stub_private_api
      app = create_application
      user = add_new_user(@account, :deleted => true)
      create_app_user(:application => app, :user => user)
      license_count = 10
      contract = create_license(:contract_type => Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], :application_id => app.id, :current_data_attributes => ({ :license_count => license_count }))
      contract_renewal = contract.renewals.first
      contract_renewal.update_columns(:status => Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      license_cost = contract.renewals.first.renewal_items.first.cost
      get(:index, controller_params(:type => :compliances))
      assert_response(200)
      expect(construct_insight_index([app], [license_cost], license_count, 1, "compliances", "user_deactivated", 0, true)).to(eq(parse_response(response.body)))
    end
    it("index with application with deleted app user with license with logo url private") do
      begin
        (stub_private_api
        app = create_application
        software_directory = Directory::Software.find_or_create_by(:name => "Test Software")
        app.update_columns(:directory_ref_id => software_directory.id)
        software_directory.update_columns(:additional_data => ActiveSupport::HashWithIndifferentAccess.new("logo_uploaded" => true))
        user = add_new_user(@account, :deleted => true)
        create_app_user(:application => app, :user => user)
        license_count = 10
        contract = create_license(:contract_type => Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], :application_id => app.id, :current_data_attributes => ({ :license_count => license_count }))
        contract_renewal = contract.renewals.first
        contract_renewal.update_columns(:status => Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
        license_cost = contract.renewals.first.renewal_items.first.cost
        get(:index, controller_params(:type => :compliances))
        assert_response(200)
        expect(construct_insight_index([app], [license_cost], license_count, 1, "compliances", "user_deactivated", 0, true, software_directory.cdn_logo_url)).to(eq(parse_response(response.body))))
      ensure
        Directory::Software.where(:name => "Test Software").destroy_all
      end
    end
    it("index multiple deleted app users") do
      app = create_application
      deleting = true
      3.times do
        user = add_new_user(@account, :deleted => deleting)
        create_app_user(:application => app, :user => user)
        deleting = (not deleting)
      end
      license_count = 10
      contract = create_license(:contract_type => Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], :application_id => app.id, :current_data_attributes => ({ :license_count => license_count }))
      contract_renewal = contract.renewals.first
      contract_renewal.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active]
      contract_renewal.save
      license_cost = contract.renewals.first.renewal_items.first.cost
      get(:index, controller_params(:type => :compliances))
      assert_response(200)
      expect(construct_insight_index([app], [license_cost], license_count, 2, "compliances", "user_deactivated", 0)).to(eq(parse_response(response.body)))
    end
    it("index with multiple licenses") do
      app = create_application
      user = add_new_user(@account, :deleted => true)
      create_app_user(:application => app, :user => user)
      license_count = 10
      license_cost = 0
      2.times do
        contract = create_license(:contract_type => Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], :application_id => app.id, :current_data_attributes => ({ :license_count => license_count }))
        contract_renewal = contract.renewals.first
        contract_renewal.update_columns(:status => Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
        contract_renewal_item = Cmdb::Contract.last.renewals.first.renewal_items.first
        contract_renewal_item.update_columns(:pricing_model => Contract::ContractConstants::PRICING_MODEL_KEYS_BY_TOKEN[:per_unit])
        license_cost = (license_cost + contract.renewals.first.renewal_items.first.cost)
      end
      get(:index, controller_params(:type => :compliances))
      assert_response(200)
      expect(construct_insight_index([app], [(license_cost * license_count)], (license_count * 2), 1, "compliances", "user_deactivated", 0)).to(eq(parse_response(response.body)))
    end
    it("index with multiple licenses with one unlimited license") do
      app = create_application
      user = add_new_user(@account, :deleted => true)
      create_app_user(:application => app, :user => user)
      license_count = 10
      license_cost = 0
      2.times do
        contract = create_license(:contract_type => Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], :application_id => app.id, :current_data_attributes => ({ :license_count => license_count }))
        contract_renewal = contract.renewals.first
        contract_renewal.update_columns(:status => Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
        license_cost = (license_cost + contract.renewals.first.renewal_items.first.cost)
      end
      contract_renewal_item = Cmdb::Contract.last.renewals.first.renewal_items.first
      contract_renewal_item.update_columns(:item_count => nil)
      get(:index, controller_params(:type => :compliances))
      assert_response(200)
      expect(construct_insight_index([app], nil, (license_count * 2), 1, "compliances", "user_deactivated")).to(eq(parse_response(response.body)))
    end
    it("index with multiple applications with some non licensed") do
      apps = []
      license_costs = []
      license_count = 10
      app_count = 5
      is_licensed = true
      app_count.times do
        app = create_application
        user = add_new_user(@account, :deleted => true)
        create_app_user(:application => app, :user => user)
        if is_licensed then
          contract = create_license(:contract_type => Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], :application_id => app.id, :current_data_attributes => ({ :license_count => license_count }))
          contract_renewal = contract.renewals.first
          contract_renewal.update_columns(:status => Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
          (license_costs << contract.renewals.first.renewal_items.first.cost)
        else
          (license_costs << nil)
        end
        is_licensed = (not is_licensed)
        (apps << app)
      end
      get(:index, controller_params(:type => :compliances))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response["insights"].last["application_id"]).to(eq(apps.first.id))
      expect(actual_response["insights"].first["application_id"]).to(eq(apps.last.id))
      expect(apps.length).to(eq(actual_response["insights"].count))
      expect(construct_insight_index(apps.reverse, license_costs.reverse, license_count, 1, "compliances", "user_deactivated", 0)).to(eq(actual_response))
    end
    ["public", "private"].each do |response_type|
      define_method("test_index_for_operational_insight_with_multiple_active_licenses_#{response_type}") do
        stub_private_api if response_type.eql?("private")
        app_arr = []
        Cmdb::Application::STATUS_CODES.keys.each do |i|
          (app_arr << create_application(:status_id => i))
        end
        app = create_application(:status_id => Cmdb::Application::STATUS_CODES.key(:managed))
        contracts = construct_licenses(app.id, 3, :current_data_attributes => ({ :status => Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active] }))
        contracts.each do |con|
          con.renewals.first.update_attribute(:status, Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
        end
        get(:index, controller_params(:type => :operational))
        assert_response(200)
        actual_response = parse_response(response.body)
        expect(actual_response["insights"].count).to(eq(1))
        expected_response = construct_insight_index([app_arr[2]], nil, nil, nil, "operational", "no_license", nil, response_type.eql?("private"))
        expect(actual_response).to(eq(expected_response))
      end
    end
    [0, 1].each do |license_count|
      define_method("test_index_for_operational_insight_with_#{license_count}_active_licenses") do
        app_arr = []
        Cmdb::Application::STATUS_CODES.keys.each do |i|
          (app_arr << create_application(:status_id => i))
        end
        if (license_count > 0) then
          app = create_application(:status_id => Cmdb::Application::STATUS_CODES.key(:managed))
          contract = create_license(:application_id => app.id)
          contract.renewals.first.update_attribute(:status, Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
        end
        get(:index, controller_params(:type => :operational))
        actual_response = parse_response(response.body)["insights"]
        assert_response(200)
        expect(actual_response.count).to(eq(1))
      end
    end
    it("index for usage with no insights") do
      get(:index, controller_params(:type => :usage))
      assert_response(200)
      expect(parse_response(response.body)["insights"]).to(eq([]))
    end
    it("index for usage insights cards") do
      app = create_application
      low_user = create_app_user(:application => app, :usage_data => 111)
      zero_user = create_app_user(:application => app)
      license_count = 10
      contract = create_license(:contract_type => Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], :application_id => app.id, :current_data_attributes => ({ :license_count => license_count }))
      contract.renewals.first.update_attribute(:status, Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      license_cost = contract.renewals.first.renewal_items.first.cost
      [:no_usage, :low_usage].each { |type| create_app_usage_insight(app, type) }
      get(:index, controller_params(:type => :usage))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(construct_insight_index([app, app], [license_cost, license_cost], license_count, 1, "usage", ["no_usage", "low_usage"], 0)).to(eq(actual_response))
    end
    it("index for usage with app having no users insights") do
      app = create_application
      2.times { create_app_user(:application => app, :usage_data => 111111111) }
      contract = create_license(:contract_type => Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], :application_id => app.id, :current_data_attributes => ({ :license_count => 15 }))
      contract.renewals.first.update_attribute(:status, Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      create_app_usage_insight(app, :low_usage)
      get(:index, controller_params(:type => :usage))
      assert_response(200)
      actual_response = parse_response(response.body)["insights"]
      expect([]).to(eq(actual_response))
    end
    it("index for usage with unlimited license") do
      app = create_application
      zero_user = create_app_user(:application => app)
      create_app_usage_insight(app, :no_usage)
      license_count = 10
      license_cost = 0
      2.times do
        contract = create_license(:contract_type => Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], :application_id => app.id, :current_data_attributes => ({ :license_count => license_count }))
        contract.renewals.first.update_attribute(:status, Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
        license_cost = (license_cost + contract.renewals.first.renewal_items.first.cost)
      end
      contract_renewal_item = Cmdb::Contract.last.renewals.first.renewal_items.first
      contract_renewal_item.update_attribute(:item_count, nil)
      get(:index, controller_params(:type => :usage))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(construct_insight_index([app], nil, (license_count * 2), 1, "usage", "no_usage")).to(eq(parse_response(response.body)))
    end
    it("update by passing an invalid field private") do
      stub_private_api
      app = create_application
      create_app_user(:application => app)
      create_app_usage_insight(app, :no_usage)
      put(:update, construct_params(:id => app.id, :invalid_param => true))
      assert_response(400)
      match_json([bad_request_error_pattern("invalid_param", :invalid_field)])
      app.destroy
    end
    it("update by passing integer in usage type") do
      app = create_application
      create_app_user(:application => app)
      create_app_usage_insight(app, :no_usage)
      put(:update, construct_params(:id => app.id, :usage_type => 1, :reviewed => true))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_json([bad_request_error_pattern("usage_type", :"The value provided is of type Integer.It should be of type String", :code => :datatype_mismatch)])
      app.destroy
    end
    it("update by passing random string in usage type") do
      app = create_application
      create_app_user(:application => app)
      create_app_usage_insight(app, :no_usage)
      put(:update, construct_params(:id => app.id, :usage_type => ("a" * 50), :reviewed => true))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_json([bad_request_error_pattern("usage_type", :"It should be one of these values: 'no_usage,low_usage'", :code => :invalid_value)])
      app.destroy
    end
    it("update by passing integer in reviewed field") do
      app = create_application
      create_app_user(:application => app)
      create_app_usage_insight(app, :no_usage)
      put(:update, construct_params(:id => app.id, :usage_type => "no_usage", :reviewed => 1))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_json([bad_request_error_pattern("reviewed", :"The value provided is of type Integer.It should be of type Boolean", :code => :datatype_mismatch)])
      app.destroy
    end
    it("update of low usage insight in the absense of it but with no usage") do
      app = create_application
      create_app_user(:application => app)
      create_app_usage_insight(app, :no_usage)
      put(:update, construct_params(:id => app.id, :usage_type => "low_usage", :reviewed => true))
      assert_response(404)
      app.destroy
    end
    it("update of no usage insight in the absense of it but with low usage") do
      app = create_application
      create_app_user(:application => app)
      create_app_usage_insight(app, :low_usage)
      put(:update, construct_params(:id => app.id, :usage_type => "no_usage", :reviewed => true))
      assert_response(404)
      app.destroy
    end
    it("update only low usage insight") do
      app = create_application
      create_app_user(:application => app)
      create_app_usage_insight(app, :low_usage)
      create_app_usage_insight(app, :no_usage)
      put(:update, construct_params(:id => app.id, :usage_type => "no_usage", :reviewed => true))
      assert_response(200)
      expect(true).to(eq(app.application_insights.find_by(:type_id => Cmdb::ApplicationInsight::USAGE_INSIGHT_TYPES[:no_usage]).reviewed))
      expect(false).to(eq(app.application_insights.find_by(:type_id => Cmdb::ApplicationInsight::USAGE_INSIGHT_TYPES[:low_usage]).reviewed))
      app.destroy
    end
    it("update only no usage insight") do
      app = create_application
      create_app_user(:application => app)
      create_app_usage_insight(app, :low_usage)
      create_app_usage_insight(app, :no_usage)
      put(:update, construct_params(:id => app.id, :usage_type => "low_usage", :reviewed => true))
      assert_response(200)
      expect(false).to(eq(app.application_insights.find_by(:type_id => Cmdb::ApplicationInsight::USAGE_INSIGHT_TYPES[:no_usage]).reviewed))
      expect(true).to(eq(app.application_insights.find_by(:type_id => Cmdb::ApplicationInsight::USAGE_INSIGHT_TYPES[:low_usage]).reviewed))
      app.destroy
    end
    it("update for an ignored application private") do
      stub_private_api
      app = create_application(:status_id => Cmdb::Application::STATUS_CODES.key(:ignored))
      create_app_user(:application => app)
      create_app_usage_insight(app, :no_usage)
      put(:update, construct_params(:id => app.id, :usage_type => "no_usage", :reviewed => true))
      assert_response(200)
      expect(true).to(eq(app.application_insights.find_by(:type_id => Cmdb::ApplicationInsight::USAGE_INSIGHT_TYPES[:no_usage]).reviewed))
      app.destroy
    end
    it("update without saas app management feature") do
      begin
        (@account.features.saas_app_management.destroy
        app = create_application
        create_app_user(:application => app)
        create_app_usage_insight(app, :no_usage)
        put(:update, construct_params(:id => app.id, :usage_type => "no_usage", :reviewed => true))
        assert_response(403)
        match_json(request_error_pattern(:require_feature, :feature => "Cmdb,Saas App Management"))
        app.destroy)
      ensure
        @account.features.saas_app_management.create
      end
    end
  end
end
