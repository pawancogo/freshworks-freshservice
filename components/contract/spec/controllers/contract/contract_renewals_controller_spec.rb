require_relative '../../spec_helper'
require Rails.root.join('components/software/spec/helpers/software/applications_test_helper.rb')
module Contract
  RSpec.describe ContractRenewalsController, type: :controller, v2_controller: true do
    routes { Contract::Engine.routes }
    include(::ControllerTestHelper)
    include(::Software::ApplicationsTestHelper)
    include(::Contract::ContractsTestHelper)
    include(::Contract::ApiContractsTestHelper)
    before do
      setup
      login_as(get_admin)
    end
    it("renewals") do
      @contract = create_license(:contract_type => Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], :application_id => create_application.id, :start_date => (DateTime.now - 5.months).strftime("%Y/%m/%d"), :end_date => (DateTime.now - 4.months).strftime("%Y/%m/%d"))
      create_renewal(:contract_id => @contract.id, :status => Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending], :history_type => Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:future], :renewal_type => Contract::ContractConstants::RENEWAL_TYPE_TOKEN_OPTIONS[:renewal], :cost => rand((1000..3000)), :start_date => (DateTime.now - 3.months).strftime("%Y/%m/%d"), :end_date => (DateTime.now - 2.months).strftime("%Y/%m/%d"))
      @contract.reload
      @contract.renewals.first.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:rejected])
      create_renewal(:contract_id => @contract.id, :status => Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:approved], :history_type => Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:future], :renewal_type => Contract::ContractConstants::RENEWAL_TYPE_TOKEN_OPTIONS[:extension], :cost => rand((1000..3000)), :start_date => ("#{Date.tomorrow.strftime("%Y/%m/%d")}"), :end_date => ("#{(Date.tomorrow + 10.days).strftime("%Y/%m/%d")}"))
      get(:list_renewals, construct_params(:id => @contract.display_id))
      assert_response(200)
      match_json(renewals_index_pattern(@contract.renewals))
    end
    it("renewals for warranty type") do
      @contract = create_license(:contract_type => Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:warranty], :start_date => (DateTime.now - 5.months).strftime("%Y/%m/%d"), :end_date => (DateTime.now - 4.months).strftime("%Y/%m/%d"))
      create_renewal(:contract_id => @contract.id, :status => Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending], :history_type => Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:future], :renewal_type => Contract::ContractConstants::RENEWAL_TYPE_TOKEN_OPTIONS[:renewal], :cost => rand((1000..3000)), :start_date => (DateTime.now - 3.months).strftime("%Y/%m/%d"), :end_date => (DateTime.now - 2.months).strftime("%Y/%m/%d"))
      @contract.reload
      @contract.renewals.first.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:rejected])
      create_renewal(:contract_id => @contract.id, :status => Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:approved], :history_type => Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:future], :renewal_type => Contract::ContractConstants::RENEWAL_TYPE_TOKEN_OPTIONS[:extension], :cost => rand((1000..3000)), :start_date => ("#{Date.tomorrow.strftime("%Y/%m/%d")}"), :end_date => ("#{(Date.tomorrow + 10.days).strftime("%Y/%m/%d")}"))
      get(:list_renewals, construct_params(:id => @contract.display_id))
      assert_response(200)
      match_json(renewals_index_pattern(@contract.renewals))
    end
    it("renewals pagination") do
      @contract = create_license(:contract_type => Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease])
      create_renewal(:contract_id => @contract.id, :status => Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:approved], :history_type => Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:future], :renewal_type => Contract::ContractConstants::RENEWAL_TYPE_OPTIONS.key("cmdb.contract.extension"), :cost => rand((1000..3000)), :start_date => ("#{Date.tomorrow.strftime("%Y/%m/%d")}"), :end_date => ("#{(Date.tomorrow + 10.days).strftime("%Y/%m/%d")}"))
      get(:list_renewals, construct_params(:id => @contract.display_id, :page => 2, :per_page => 1))
      assert_response(200)
      match_json(renewals_index_pattern([@contract.renewals.second]))
    end
    it("renewals for invalid pagination params") do
      contract = create_license(:contract_type => Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease])
      get(:list_renewals, construct_params(:id => contract.display_id, :per_page => -5, :page => -2))
      assert_response(400)
      match_json(:description => "Validation failed", :errors => ([bad_request_error_pattern(:page, "It should be of type Positive Integer", :code => :invalid_value), bad_request_error_pattern(:per_page, "It should be a Positive Integer less than or equal to 100", :code => :invalid_value)]))
    end
    it("renewals for invalid contract id") do
      get(:list_renewals, construct_params(:id => (Cmdb::Contract.maximum(:id).to_i + 100)))
      assert_response(404)
      expect(response.body).to(eq(""))
    end
    it("check contracts feature") do
      begin
        (@account.make_current.features.contract.destroy
        get(:list_renewals, construct_params(:id => 100))
        assert_response(403))
      ensure
        @account.make_current.features.contract.create
      end
    end
    it('uses itam_licenses feature gate when itam_powered_from_device42 is enabled') do
      begin
        Account.current.enable_itam_powered_from_device42!
        Account.current.features.hardware_asset_management.create
        get(:list_renewals, construct_params(id: 9999999))
        assert_response(404)
      ensure
        Account.current.clear_itam_powered_from_device42!
        Account.current.features.hardware_asset_management.destroy
      end
    end
    it("check renewals privilege") do
      (stub_access_control
      build_access_control_items
      login_as(@no_contracts_agent)
      get(:list_renewals, construct_params(:id => 100))
      assert_response(403))
    end
    after do
      @account.cmdb_contracts.destroy_all
    end
  end
end
