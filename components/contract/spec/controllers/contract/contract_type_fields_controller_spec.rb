require_relative '../../spec_helper'
require_relative 'shared_contract_type_fields_controller_spec'

module Contract
  RSpec.describe ContractTypeFieldsController, type: :controller, v2_controller: true do
    routes { Contract::Engine.routes }
    include(::Contract::ApiContractTypeFieldsTestHelper)
    include(JsonPattern)
    include(::Contract::ContractsTestHelper)
    include(Cmdb::CmdbTestHelper)
    include(::ControllerTestHelper)
    before do
      setup
    end

    include_examples 'contract_type_fields_2xx', false
    include_examples 'contract_type_fields_pagination'
    include_examples 'contract_type_fields_feature'

    it('fields when itam_powered_from_device42 is enabled') do
      begin
        Account.current.enable_itam_powered_from_device42!
        Account.current.features.hardware_asset_management.create
        get(:fields, construct_params(id: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software]))
        assert_response(200)
      ensure
        Account.current.clear_itam_powered_from_device42!
        Account.current.features.hardware_asset_management.destroy
      end
    end

    it("check contract privilege") do
      (stub_access_control
      build_access_control_items
      login_as(@no_manage_configuration_agent)
      get(:fields, construct_params(:id => Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software]))
      assert_response(403))
    end

    after do
      Cmdb::ContractTypeField.all.each { |field| field.destroy }
    end
  end
end
