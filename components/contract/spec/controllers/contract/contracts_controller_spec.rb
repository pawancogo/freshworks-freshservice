# frozen_string_literal: true
require_relative '../../spec_helper'
require_relative 'shared_contracts_controller_spec'
require Rails.root.join('components/software/spec/helpers/software/applications_test_helper.rb')

module Contract
  RSpec.describe ContractsController, type: :controller, v2_controller: true do
    routes { Contract::Engine.routes }
    include(JsonPattern)
    include(::Software::ApplicationsTestHelper)
    include(::Contract::ContractsTestHelper)
    include(::ControllerTestHelper)
    include(::Contract::ApiContractsTestHelper)
    include(::Contract::ApiContractTypeFieldsTestHelper)
    include(GroupHelper)
    include(::Cmdb::VendorHelper)
    include(AttachmentHelper)
    include Cmdb::CmdbTestHelper

    before do
      setup
      common_setup
    end
    @before_all_run = false
    def common_setup
      return if @before_all_run
      @agent.make_current
      Cmdb::Contract.destroy_all
      @contracts = []
      application = create_application
      10.times do |i|
        (@contracts << create_license(application_id: application.id, name: "CNTR - #{Time.now.to_i}#{i}", contract_id: "CNTR-#{Time.now.to_i}-#{i}"))
      end
      @before_all_run = true
    end
    it('index') do
      get(:index, controller_params)
      assert_response(200)
    end
    it('index and show contracts listing') do
      contracts = Account.current.cmdb_contracts.all
      @contract = @contracts.last
      create_renewal(contract_id: @contract.id, requester_id: @contract.requester_id, approver_id: @agent.id, status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending], history_type: Contract::ContractConstants::HISTORY_KEYS_BY_TOKEN[:current], renewal_type: Contract::ContractConstants::RENEWAL_TYPE_OPTIONS.key('cmdb.contract.renewal'), cost: rand((1000..3000)), start_date: (DateTime.now + 1.day).strftime('%Y-%m-%d %H:%M:%S'), end_date: (DateTime.now + 1.year).strftime('%Y-%m-%d %H:%M:%S'))
      @contract.renewal.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:approved]
      @contract.renewal.save
      get(:index, controller_params)
      assert_response(200)
      match_json(contracts_index_pattern(contracts))
      get(:show, construct_params(id: contracts.last.display_id))
      assert_response(200)
      match_json(contracts_pattern(contracts.last))
    end
    it('show lease contract') do
      contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease])
      (@contracts << contract)
      get(:show, construct_params(id: contract.display_id))
      assert_response(200)
      match_json(contracts_pattern(contract, Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]))
    end
    it('show maintenance contract') do
      contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance])
      (@contracts << contract)
      get(:show, construct_params(id: contract.display_id))
      assert_response(200)
      match_json(contracts_pattern(contract, Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance]))
    end
    it('show warranty contract') do
      contract = create_contract({ current_data_attributes: {} })
      contract = create_license({contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:warranty], contract_id: contract.id})
      (@contracts << contract)
      get(:show, construct_params(id: contract.display_id))
      assert_response(200)
      match_json(contracts_pattern(contract, Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:warranty]))
    end
    it('handle show request for missing contract') do
      get(:show, construct_params(id: (Cmdb::Contract.maximum(:id).to_i + 100)))
      assert_response(404)
      expect(response.body).to(eq(''))
    end
    it('index for pagination') do
      contracts = Account.current.cmdb_contracts.all.order(id: :desc)
      get(:index, controller_params(per_page: 5, page: 2))
      assert_response(200)
      match_json(contracts_index_pattern(contracts[(5..9)]))
    end
    it('check contract privilege') do
      (stub_access_control
       build_access_control_items
       login_as(@no_contracts_agent)
       get(:index, controller_params)
       assert_response(403))
    end
    it('check contracts feature') do
      begin
        (@account.make_current.features.contract.destroy
         get(:index, controller_params)
         assert_response(403))
      ensure
        @account.make_current.features.contract.create
      end
    end
    it('should search contracts based on the - Contract Name and  Contract Number') do
      search_term = @contracts.first.name
      searched_contracts = Account.current.cmdb_contracts.where('name like ? OR display_id like ?', search_term, search_term)
      allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(Search::Utils.wrap_paginate(searched_contracts, 1, 0, 1)))
      get(:search, controller_params(q:search_term , qf: 'name'))
      assert_response(200)
    end
    it('search contracts - missing params') do # Added for coverage
      get(:search, controller_params(qf: 'name'))
      assert_response(400)
    end
    it('pagination invalid per page param') do
      get(:index, controller_params(per_page: -5, page: 2))
      assert_response(400)
      match_json(description: 'Validation failed', errors: ([bad_request_error_pattern(:per_page, 'It should be a Positive Integer less than or equal to 100', code: :invalid_value)]))
    end
    it('pagination invalid page param') do
      get(:index, controller_params(per_page: 5, page: -2))
      assert_response(400)
      match_json(description: 'Validation failed', errors: ([bad_request_error_pattern(:page, 'It should be of type Positive Integer', code: :invalid_value)]))
    end
    it('renewal item attributes') do
      contract = create_license(application_id: Cmdb::Application.first.id, name: 'Allow License Contract', renewal_item_attributes: ({ allow_license: true }))
      get(:show, construct_params(id: contract.display_id))
      assert_response(200)
      match_json(contracts_pattern(contract))
    end
    it('contract visibility for agent in group') do
      begin
        (stub_access_control
         build_access_control_items
         ws_info = {
           workspace_info: [
             {
               workspace_id: Workspace.primary_workspace_display_id,
               observer_of: [],
               member_of: [@privileged_group.id, @unprivileged_group.id],
               roles: [
                 {
                   role_id: @view_contracts_role.id,
                   scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups'],
                   group_id: @privileged_group.id
                 }
               ]
             }
           ]
         }
         view_spec_group_esm_agent = add_test_esm_agent(@account, ws_info)
         login_as(view_spec_group_esm_agent)
         contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance], group_id: @privileged_group.id)
         get(:show, construct_params(id: contract.display_id))
         assert_response(200)
         expected_contract = contracts_pattern(contract, Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance]))
        match_json(expected_contract)
      ensure

      end
    end
    it('contract visibility for agent not in group') do
      begin
        (stub_access_control
         build_access_control_items
         login_as(@view_spec_group_agent)
         contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance], group_id: @unprivileged_group.id)
         get(:show, construct_params(id: contract.display_id))
         assert_response(404))
      ensure

      end
    end

    context '#contracts create' do
      before(:each) do
        @params = create_contract_params(type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease], visible_to: Workspace.primary_workspace.groups.first.id)
      end

      include_examples 'contracts_create'

      it('should create contract with custom fields') do
        cf_text = create_custom_field_for_contract_type(Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease], field_name: 'text', position: 1)
        cf_dropdown = create_custom_field_for_contract_type(Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease], field_type: 'custom_dropdown', column_name: 'cf_str02', field_name: 'dropdown_new', position: 2)
        cf_check = create_custom_field_for_contract_type(Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease], field_type: 'custom_checkbox', column_name: 'cf_boolean01', field_name: 'check', position: 3)
        choices = create_contract_type_custom_field_choices(cf_dropdown, [{ value: 'first', position: 1, name: 'First' }, { value: 'second', position: 2, name: 'Second' }])
        @params[:custom_fields] = {}
        @params[:custom_fields][cf_text.name] = 'Test'
        @params[:custom_fields][cf_dropdown.name] = choices.first[:value]
        @params[:custom_fields][cf_check.name] = true
        post(:create, construct_params(@params))
        assert_response(201)
        contract = @account.cmdb_contracts.find_by(contract_id: @params[:contract_number])
        expect(contract).to_not(be_nil)
        expect(contract.custom_field[cf_text.name]).to(eq(@params[:custom_fields][cf_text.name]))
        expect(contract.custom_field[cf_dropdown.name]).to(eq(@params[:custom_fields][cf_dropdown.name]))
        expect(contract.custom_field[cf_check.name]).to(eq(@params[:custom_fields][cf_check.name]))
        match_json(contracts_pattern(contract, Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]))
      end

      it('should get custom fields from @item when contract_type_id not in params') do
        cf_text = create_custom_field_for_contract_type(Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease], field_name: 'item_text', position: 1)
        contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease])
        controller.instance_variable_set(:@item, contract)
        controller.instance_variable_set(:@current_account, Account.current)
        controller.params = ActionController::Parameters.new({ cmdb_contract: {} })
        allow(controller).to receive(:cname).and_return(:cmdb_contract)
        result = controller.send(:custom_fields)
        expect(result).to include(cf_text)
        expect(result).to eq(contract.type.custom_fields)
      end

      it('should get custom fields from @item when contract_type_by_id returns nil') do
        cf_text = create_custom_field_for_contract_type(Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease], field_name: 'item_text', position: 1)
        contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease])
        controller.instance_variable_set(:@item, contract)
        controller.instance_variable_set(:@current_account, Account.current)
        allow(Account.current).to receive(:contract_type_by_id).and_return(nil)
        controller.params = ActionController::Parameters.new({ cmdb_contract: { contract_type_id: 99999 } })
        allow(controller).to receive(:cname).and_return(:cmdb_contract)
        result = controller.send(:custom_fields)
        expect(result).to include(cf_text)
        expect(result).to eq(contract.type.custom_fields)
      end

      it('without value for a mandatory custom field') do
        cf_check = create_custom_field_for_contract_type(Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease], field_type: 'custom_checkbox', column_name: 'cf_boolean01', field_name: 'check', position: 3, required: true)
        post(:create, construct_params(@params))
        assert_response(400)
        match_json([bad_request_error_pattern(cf_check.name, 'It should be of type Boolean', code: :datatype_mismatch)])
      end

      it('without manage contracts privilege') do
        stub_access_control
        build_access_control_items
        login_as(@no_manage_configuration_agent)
        @no_manage_configuration_agent.make_current
        params = create_contract_params(type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease])
        post(:create, controller_params(params))
        assert_response(403)
      end
    end

    context '#contracts update' do
      include_examples 'contracts_update'

      it('without value for a mandatory custom field') do
        contract = create_license({contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]})
        cf_text = create_custom_field_for_contract_type(Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease], field_name: 'tex', position: 1, required: true)
        put(:update, construct_params({ id: contract.display_id, name: "#{Faker::Lorem.words(number: 1).join}"}))
        assert_response(400)
        match_json([bad_request_error_pattern(cf_text.name, 'It should be of type String', code: :missing_field)])
      end

      it('update without manage contracts privilege') do
        begin
          stub_access_control
          build_access_control_items
          login_as(@no_manage_configuration_agent)
          @no_manage_configuration_agent.make_current
          contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], application_id: create_application.id)
          put(:update, construct_params(id: contract.display_id))
          assert_response(403)
        ensure
        end
      end

      it('check contract privilege submit for approval') do
        begin
          stub_access_control
          build_access_control_items
          login_as(@no_manage_configuration_agent)
          contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance])
          put(:update, construct_params(id: contract.display_id, operation: 'submit-for-approval'))
          assert_response(403)
          match_json(request_error_pattern(:access_denied))
        ensure
          contract.destroy
        end
      end

      it('check contract approval privilege') do
        begin
          contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance])
          build_access_control_items
          login_as(@no_contracts_agent)
          put(:update, construct_params(id: contract.display_id, operation: 'approve'))
          assert_response(403)
          match_json(request_error_pattern(:access_denied))
        ensure
          contract.destroy
        end
      end

      it('reject view contracts privilege') do
        begin
          build_access_control_items
          login_as(@view_member_group_agent)
          contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance], group_id: @privileged_group.id, current_data_attributes: ({ approver_id: @view_member_group_agent.id }))
          contract.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending])
          put(:update, construct_params(id: contract.display_id, operation: 'reject', reason_to_reject: ("#{Faker::Lorem.sentence(word_count: 3)}")))
          assert_response(403)
          match_json(request_error_pattern(:access_denied))
        ensure
          contract.destroy
        end
      end
    end

    context '#contracts associated assets' do
      include_examples 'contracts_associated_assets'

      it('without view contracts privilege') do
        contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance])
        build_access_control_items
        login_as(@no_contracts_agent)
        get(:associated_assets, construct_params(id: contract.display_id))
        assert_response(403)
        match_json(request_error_pattern(:access_denied))
      end

      it('visibility for agent in group') do
        stub_access_control
        build_access_control_items
        ws_info = {
          workspace_info: [
            {
              workspace_id: Workspace.primary_workspace_display_id,
              observer_of: [],
              member_of: [@privileged_group.id, @unprivileged_group.id],
              roles: [
                {
                  role_id: @view_contracts_role.id,
                  scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups'],
                  group_id: @privileged_group.id
                }
              ]
            }
          ]
        }
        view_spec_group_esm_agent = add_test_esm_agent(@account, ws_info)
        login_as(view_spec_group_esm_agent)
        asset = factory_bot_asset_instance
        associated_assets = ([] << asset)
        contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance], group_id: @privileged_group.id, contract_items_attributes: ({ item_ids: associated_assets.map(&:id).join(',') }))
        get(:associated_assets, construct_params(id: contract.display_id))
        assert_response(200)
        match_json(associated_assets_index_pattern(associated_assets))
      end

      it('visibility for agent not in group') do
        stub_access_control
        build_access_control_items
        login_as(@view_spec_group_agent)
        asset = factory_bot_asset_instance
        associated_assets = ([] << asset)
        contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance], group_id: @unprivileged_group.id, contract_items_attributes: ({ item_ids: associated_assets.map(&:id).join(',') }))
        get(:associated_assets, construct_params(id: contract.display_id))
        assert_response(404)
      end
    end

    it('attachments for empty response') do
      begin
        (contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance])
         get(:attachments, construct_params(id: contract.display_id))
         assert_response(200)
         associated_assets_response = JSON.parse(response.body)['attachments']
         expect([]).to(eq(associated_assets_response)))
      ensure
        contract.destroy
      end
    end
    it('attachments pagination') do
      begin
        (contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance], build_attachments: true)
         attachments = contract.attachments
         get(:attachments, construct_params(id: contract.display_id, page: 2, per_page: 1))
         assert_response(200)
         resp = JSON.parse(response.body)['attachments']
         expect(1).to(eq(resp.count))
         match_json(attachments_index_pattern([attachments[1]])))
      ensure
        # do nothing
      end
    end
    it('attachments without view contract permission') do
      begin
        (contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance])
         build_access_control_items
         login_as(@no_contracts_agent)
         get(:attachments, construct_params(id: contract.display_id))
         assert_response(403)
         match_json(request_error_pattern(:access_denied)))
      ensure
        (
        contract.destroy)
      end
    end
    it('attachments without contract feature') do
      begin
        (@account.features.contract.destroy
         contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance])
         get(:attachments, construct_params(id: contract.display_id))
         assert_response(403))
      ensure
        @account.make_current.features.contract.create
      end
    end
    it('attachments invalid id') do
      get(:attachments, construct_params(id: (Cmdb::Contract.maximum(:id).to_i + 1000)))
      assert_response(404)
    end

    after do
      Cmdb::Contract.all.each { |contract| contract.destroy }
    end

    # Test Classification: Happy Scenarios - Testing inventory-based filtering for device_id in index action
    describe 'GET #index with device_id filtering' do
      context 'when device_id parameter is provided and account is powered by Device42' do
        before do
          allow(Account).to receive(:current).and_return(@account)
          allow(@account).to receive(:itam_powered_from_device42?).and_return(true)
          @account.features.hardware_asset_management.create
        end

        after do
          @account.features.hardware_asset_management.destroy
        end

        let!(:device) { Itam::Device.new(device_id: 123) }
        let!(:vendor) { Itam::Vendor.new(vendor_id: 123) }
        let!(:contract_with_device) do
          contract = create_license(name: 'Contract with Device', d42_vendor_id: vendor.id, contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease])
          contract.contract_items.create!(item_id: device.id, item_type: Cmdb::ContractItem::D42_ITEM_TYPES[:device])
          contract
        end
        let!(:contract_without_device) do
          create_license(name: 'Contract without Device', contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease], d42_vendor_id: vendor.id)
        end

        it 'returns only contracts associated with the specified device' do
          get(:index, construct_params(device_id: device.id))
          assert_response(200)

          response_data = parse_response(response.body).deep_symbolize_keys
          contract_ids = response_data[:contracts].map { |c| c[:id] }

          expect(contract_ids).to include(contract_with_device.display_id)
          expect(contract_ids).not_to include(contract_without_device.display_id)
        end
      end
    end

    # Test Classification: Happy Scenarios - Testing inventory-based filtering for resource_id in index action
    describe 'GET #index with resource_id filtering' do
      context 'when resource_id parameter is provided and account is powered by Device42' do
        before do
          allow(Account).to receive(:current).and_return(@account)
          allow(@account).to receive(:itam_powered_from_device42?).and_return(true)
          @account.features.hardware_asset_management.create
        end

        after do
          @account.features.hardware_asset_management.destroy
        end

        let!(:resource) { Itam::Device.new(device_id: 123) }
        let!(:vendor) { Itam::Vendor.new(vendor_id: 123) }
        let!(:contract_with_resource) do
          contract = create_license(name: 'Contract with Resource', d42_vendor_id: vendor.id, contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease])
          contract.contract_items.create!(item_id: resource.id, item_type: Cmdb::ContractItem::D42_ITEM_TYPES[:resource])
          contract
        end
        let!(:contract_without_resource) do
          create_license(name: 'Contract without Resource', d42_vendor_id: vendor.id, contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease])
        end

        it 'returns only contracts associated with the specified resource' do
          get(:index, construct_params(resource_id: resource.id))
          assert_response(200)

          response_data = parse_response(response.body).deep_symbolize_keys
          contract_ids = response_data[:contracts].map { |c| c[:id] }

          expect(contract_ids).to include(contract_with_resource.display_id)
          expect(contract_ids).not_to include(contract_without_resource.display_id)
        end
      end
    end

    # Test Classification: Happy Scenarios - Testing inventory-based filtering for asset_id in index action
    describe 'GET #index with asset_id filtering' do
      context 'when asset_id parameter is provided and account is powered by Device42' do
        before do
          allow(Account).to receive(:current).and_return(@account)
          allow(@account).to receive(:itam_powered_from_device42?).and_return(true)
          @account.features.hardware_asset_management.create
        end

        after do
          @account.features.hardware_asset_management.destroy
        end

        let!(:asset) { Itam::Device.new(device_id: 123) }
        let!(:vendor) { Itam::Vendor.new(vendor_id: 123) }
        let!(:contract_with_asset) do
          contract = create_license(name: 'Contract with Asset', d42_vendor_id: vendor.id, contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease])
          contract.contract_items.create!(item_id: asset.id, item_type: Cmdb::ContractItem::D42_ITEM_TYPES[:asset])
          contract
        end
        let!(:contract_without_asset) do
          create_license(name: 'Contract without Asset', d42_vendor_id: vendor.id, contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease])
        end

        it 'returns only contracts associated with the specified asset' do
          get(:index, construct_params(asset_id: asset.id))
          assert_response(200)

          response_data = parse_response(response.body).deep_symbolize_keys
          contract_ids = response_data[:contracts].map { |c| c[:id] }

          expect(contract_ids).to include(contract_with_asset.display_id)
          expect(contract_ids).not_to include(contract_without_asset.display_id)
        end
      end
    end

    # Test Classification: Edge Cases - Testing multiple inventory ID filters combined
    describe 'GET #index with multiple inventory ID filters' do
      context 'when multiple inventory IDs are provided' do
        before do
          allow(Account).to receive(:current).and_return(@account)
          allow(@account).to receive(:itam_powered_from_device42?).and_return(true)
          @account.features.hardware_asset_management.create
        end

        after do
          @account.features.hardware_asset_management.destroy
        end

        let!(:device) { Itam::Device.new(device_id: 123) }
        let!(:vendor) { Itam::Vendor.new(vendor_id: 123) }
        let!(:resource) { Itam::Device.new(device_id: 1232) }
        let!(:contract_with_device) do
          contract = create_license(name: 'Contract with Device', d42_vendor_id: vendor.id, contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease])
          contract.contract_items.create!(item_id: device.id, item_type: Cmdb::ContractItem::D42_ITEM_TYPES[:device])
          contract
        end
        let!(:contract_with_resource) do
          contract = create_license(name: 'Contract with Resource', d42_vendor_id: vendor.id, contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease])
          contract.contract_items.create!(item_id: resource.id, item_type: Cmdb::ContractItem::D42_ITEM_TYPES[:resource])
          contract
        end

        it 'returns contracts matching any of the provided inventory IDs' do
          get(:index, construct_params(device_id: device.id, resource_id: resource.id))
          assert_response(200)

          response_data = parse_response(response.body).deep_symbolize_keys
          contract_ids = response_data[:contracts].map { |c| c[:id] }

          expect(contract_ids).to include(contract_with_device.display_id)
          expect(contract_ids).to include(contract_with_resource.display_id)
        end
      end
    end

    # Test Classification: Edge Cases - Testing inventory filtering when not powered by Device42
    describe 'GET #index with inventory IDs when not Device42 powered' do
      context 'when account is not powered by Device42' do
        before do
          allow(Account).to receive(:current).and_return(@account)
          allow(@account).to receive(:itam_powered_from_device42?).and_return(false)
        end

        it 'returns 400 error for device_id parameter' do
          get(:index, construct_params(device_id: 123))
          assert_response(400)
        end

        it 'returns 400 error for resource_id parameter' do
          get(:index, construct_params(resource_id: 456))
          assert_response(400)
        end

        it 'returns 400 error for asset_id parameter' do
          get(:index, construct_params(asset_id: 789))
          assert_response(400)
        end
      end
    end

  end
end
