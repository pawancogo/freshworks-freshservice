require_relative '../../spec_helper'
require_relative 'shared_contract_types_controller_spec'

module Contract
  RSpec.describe ContractTypesController, type: :controller, v2_controller: true do
    routes { Contract::Engine.routes }
    include(::Contract::ApiContractTypesTestHelper)
    include(JsonPattern)
    include(::Cmdb::CmdbTestHelper)
    include(::ControllerTestHelper)
    before do
      setup
      common_setup
    end
    @before_all_run = false
    def common_setup
      return if @before_all_run
      @contract_types = []
      2.times { (@contract_types << create_contract_type) }
      @before_all_run = true
    end

    include_examples 'contract_types_index_2xx'
    include_examples 'contract_types_index_feature'
    include_examples 'contract_types_index_pagination'

    it('index when itam_powered_from_device42 is enabled') do
      begin
        Account.current.enable_itam_powered_from_device42!
        Account.current.features.hardware_asset_management.create
        get(:index, controller_params)
        assert_response(200)
      ensure
        Account.current.clear_itam_powered_from_device42!
        Account.current.features.hardware_asset_management.destroy
      end
    end

    it('check contract privilege') do
      stub_access_control
      build_access_control_items
      login_as(@no_manage_configuration_agent)
      get(:index, controller_params)
      assert_response(403)
    end

    after do
      Cmdb::ContractType.all.each_with_index do |contract_type, i|
        contract_type.destroy if (contract_type.id == @contract_types[i]&.id)
      end
    end
  end
end
