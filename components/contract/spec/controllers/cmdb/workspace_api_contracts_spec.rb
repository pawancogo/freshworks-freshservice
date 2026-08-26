# frozen_string_literal: true
require_relative '../../spec_helper'
require Rails.root.join('spec/support/roles_helper.rb')
require Rails.root.join('spec/support/users_helper.rb')
require Rails.root.join('spec/support/group_helper.rb')
require Rails.root.join('components/cmdb/spec/helpers/cmdb/cmdb_test_helper.rb')
require Rails.root.join('components/cmdb/spec/helpers/cmdb/vendor_helper.rb')

RSpec.describe Contract::ContractsController, type: :controller, v2_controller: true do
  routes { Contract::Engine.routes }

  include RolesHelper
  include UsersHelper
  include GroupHelper
  include Cmdb::VendorHelper
  include Cmdb::CmdbTestHelper
  include Contract::ApiContractsTestHelper
  include Contract::ContractsTestHelper

  setup :activate_authlogic

  context 'cmdb_contracts' do
    before_all do
      @account.reload.make_current
      @ws1 = @account.workspaces.create(
        name: 'Workspace1', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active],
        template_type: Workspace::TEMPLATE_TYPE[:it]
      )

      @ws2 = @account.workspaces.create(
        name: 'Workspace2', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active],
        template_type: Workspace::TEMPLATE_TYPE[:it]
      )

      @view_role = create_role(privilege_list: ['view_contracts'])
      @manage_role = create_role(privilege_list: ['manage_contracts'])
      @delete_role = create_role(privilege_list: ['delete_contracts'])
    end

    before do
      allow_any_instance_of(Workspace::Path::WebPath).to receive(:matches?).and_return(true)
      @account.reload.make_current
    end

    after(:each) do
      @account.reload.make_current
    end

    it 'should create contract with workspace' do
      vendor = create_itil_vendor
      wg = create_group(@account, workspace_id: @ws1.display_id)
      ws_info = {
        workspace_info: [
          {workspace_id: @ws1.display_id, observer_of: [], member_of: [], roles:[{role_id: @manage_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      log_in(user)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
      @request.env['CONTENT_TYPE'] = 'application/json'

      contract_params = create_contract_params(type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance], visible_to: wg.id, vendor_id: vendor.id)
      post :create, params: contract_params.merge!(workspace_id: @ws1.display_id, version: 'v2'), format: :json

      response.status.should be_eql(201)
      res = JSON.parse(response.body).with_indifferent_access[:contract]
      contract_params[:contract_number].should be_eql(res[:contract_number])
      @ws1.display_id.should be_eql(res[:workspace_id])
    end

    it 'should create contract in primary workspace when workspace_id is not provided' do
      vendor = create_itil_vendor
      wg = create_group(@account, workspace_id: Workspace.primary_workspace_display_id)
      ws_info = {
        workspace_info: [
          {workspace_id: Workspace.primary_workspace_display_id, observer_of: [], member_of: [],
            roles:[{role_id: @manage_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      log_in(user)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
      @request.env['CONTENT_TYPE'] = 'application/json'

      contract_params = create_contract_params(type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance], visible_to: wg.id, vendor_id: vendor.id)
      post :create, params: contract_params.merge!(version: 'v2', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID), format: :json

      response.status.should be_eql(201)
      res = JSON.parse(response.body).with_indifferent_access[:contract]
      contract_params[:contract_number].should be_eql(res[:contract_number])
      res[:workspace_id].should be_eql(Workspace.primary_workspace_display_id)
    end

    describe 'ESM Cases with workspace_id' do
      before(:each) do
        ws_info = {
          workspace_info: [
            {workspace_id: Workspace.primary_workspace_display_id, observer_of: [], member_of: [], roles:[{role_id: @manage_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
          ]
        }
        user = add_test_esm_agent(@account, ws_info)
        log_in(user)
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
        @request.env['CONTENT_TYPE'] = 'application/json'
      end

      it('should create contract when workspace_id is provided') do
        group = create_group(@account, workspace_id: Workspace.primary_workspace_display_id)
        params = create_contract_params(type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:warranty], workspace_id: Workspace.primary_workspace_display_id, visible_to: group.id)
        post(:create, construct_params(params))
        assert_response(201)
        res = JSON.parse(response.body).with_indifferent_access[:contract]
        res[:workspace_id].should be_eql(Workspace.primary_workspace_display_id)
      end

      it('should throw validation when creating contract with invalid workspace_id') do
        params = create_contract_params(type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:warranty], workspace_id: Workspace.primary_workspace_display_id.to_s)
        post(:create, construct_params(params))
        assert_response(400)
        match_json([bad_request_error_pattern('workspace_id', 'The value provided is of type String.It should be of type Positive Integer', code: :invalid_field)])
      end
    end

    it 'should not create contract when workspace is archived' do
      vendor = create_itil_vendor
      wg = create_group(@account, workspace_id: @ws1.display_id)
      ws_info = {
        workspace_info: [
          {workspace_id: @ws1.display_id, observer_of: [], member_of: [],
            roles:[{role_id: @manage_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      log_in(user)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
      @request.env['CONTENT_TYPE'] = 'application/json'

      allow_any_instance_of(Workspace).to receive(:visible?).and_return(false)

      contract_params = create_contract_params(type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance], visible_to: wg.id, vendor_id: vendor.id)

      post :create, params: contract_params.merge!(workspace_id: @ws1.display_id, version: 'v2'), format: :json

      response.status.should be_eql(400)
      response.body.should =~ /not a valid workspace/i
    end

    it 'should not be created with invalid workspace group' do
      vendor = create_itil_vendor
      ws_info = {
        workspace_info: [
          {workspace_id: @ws1.display_id, observer_of: [], member_of: [], roles:[{role_id: @manage_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      log_in(user)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
      @request.env['CONTENT_TYPE'] = 'application/json'
      allow_any_instance_of(Cmdb::Contract).to receive(:workspace_id_changed?).and_return(nil)
      contract_params = create_contract_params(type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance], vendor_id: vendor.id)
      post :create, params: contract_params.merge!(workspace_id: @ws1.display_id, version: 'v2'), format: :json
      response.status.should be_eql(400)
      expect(JSON.parse(response.body)['errors'].first['message'].eql?("There is no group which corresponds to this ID: #{@group.id}")).to eq(true)
    end

    it('move workspace - user has provision to new workspace') do
      vendor = create_itil_vendor
      ws_info = {
        workspace_info: [
          { workspace_id: @ws1.display_id, observer_of: [], member_of: [],
            roles: [{ role_id: @manage_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] },
          { workspace_id: @ws2.display_id, observer_of: [], member_of: [],
            roles: [{ role_id: @manage_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] }
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      log_in(user)
      @request.env['HTTP_AUTHORIZATION'] =
        ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
      @request.env['CONTENT_TYPE'] = 'application/json'
      contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease],
                                workspace_id: @ws1.display_id, vendor_id: vendor.id)
      params = { id: contract.display_id, workspace_id: @ws2.display_id }
      contract.workspace_id.should be_eql(@ws1.display_id)
      put :move_workspace, params: params, format: :json
      contract.reload
      contract.workspace_id.should be_eql(@ws2.display_id)
    ensure
      vendor.destroy
      user.destroy
      contract.destroy
    end

    it('move workspace - user does not have provision to new workspace') do
      vendor = create_itil_vendor
      ws_info = {
        workspace_info: [
          { workspace_id: @ws1.display_id, observer_of: [], member_of: [],
            roles: [{ role_id: @manage_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] }
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      log_in(user)
      @request.env['HTTP_AUTHORIZATION'] =
        ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
      @request.env['CONTENT_TYPE'] = 'application/json'
      contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease],
                                workspace_id: @ws1.display_id, vendor_id: vendor.id)
      params = { id: contract.display_id, workspace_id: @ws2.display_id }
      put :move_workspace, params: params, format: :json
      response.status.should be_eql(403)
    ensure
      vendor.destroy
      user.destroy
      contract.destroy
    end

    it 'should not be shown without workspace privilege' do
      vendor = create_itil_vendor
      contract1 = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease], workspace_id: @ws1.display_id, vendor_id: vendor.id)

      ws_info = {
        workspace_info: [
          {workspace_id: @ws1.display_id, observer_of: [], member_of: [], roles:[{role_id: @view_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      log_in(user)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
      @request.env['CONTENT_TYPE'] = 'application/json'

      get :index, controller_params

      response.status.should be_eql(200)
      res = JSON[response.body].with_indifferent_access[:contracts]
      res.size.should be_eql(1)
      res.first[:contract_number].should be_eql(contract1.contract_number)
    end

    it 'should not be udpated without workspace privilege' do
      vendor = create_itil_vendor
      contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease], workspace_id: @ws1.display_id, vendor_id: vendor.id)
      ws_info = {
        workspace_info: [
          {workspace_id: @ws2.display_id, observer_of: [], member_of: [], roles:[{role_id: @manage_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      log_in(user)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
      @request.env['CONTENT_TYPE'] = 'application/json'

      put :update, params: {id: contract.display_id, name: Faker::Lorem.characters(number: 20), version: 'v2'}, format: :json

      response.status.should be_eql(403)
    end

    it 'should not be udpated if user does not have privilege at group scope' do
      vendor = create_itil_vendor
      wg1 = create_group(@account, workspace_id: @ws1.display_id)
      wg2 = create_group(@account, workspace_id: @ws1.display_id)

      contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease], workspace_id: @ws1.display_id, group_id: wg1.id, vendor_id: vendor.id)
      ws_info = {
        workspace_info: [
          {workspace_id: @ws1.display_id, observer_of: [], member_of: [wg2.id], roles:[{role_id: @manage_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups']}]}
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      log_in(user)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
      @request.env['CONTENT_TYPE'] = 'application/json'

      put :update, params: {id: contract.display_id, name: Faker::Lorem.characters(number: 20), version: 'v2'}, format: :json

      response.status.should be_eql(403)
    end

    it 'should not be udpated if user does not have privilege at assigned scope' do
      vendor = create_itil_vendor
      contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease], workspace_id: @ws1.display_id, vendor_id: vendor.id)
      ws_info = {
        workspace_info: [
          {workspace_id: @ws1.display_id, observer_of: [], member_of: [], roles:[{role_id: @manage_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items']}]}
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      log_in(user)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
      @request.env['CONTENT_TYPE'] = 'application/json'

      put :update, params: {id: contract.display_id, name: Faker::Lorem.characters(number: 20), version: 'v2'}, format: :json

      response.status.should be_eql(403)
    end

    it 'should be udpated if user has privilege at assigned scope' do
      vendor = create_itil_vendor
      ws_info = {
        workspace_info: [
          {workspace_id: @ws1.display_id, observer_of: [], member_of: [], roles:[{role_id: @manage_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items']}]}
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      log_in(user)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
      @request.env['CONTENT_TYPE'] = 'application/json'

      contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease], workspace_id: @ws1.display_id, vendor_id: vendor.id)

      put :update, params: {id: contract.display_id, name: Faker::Lorem.characters(number: 20), version: 'v2'}, format: :json

      response.status.should be_eql(200)
    end

    context 'Api filters' do
      before(:each) do
        vendor = create_itil_vendor
        @contract1 = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease],
                                    workspace_id: @ws1.display_id, vendor_id: vendor.id)
        @contract2 = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease],
                                    workspace_id: @ws2.display_id, vendor_id: vendor.id)

        ws_info = {
          workspace_info: [
            { workspace_id: @ws1.display_id, observer_of: [], member_of: [],
              roles: [{ role_id: @view_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] },
            { workspace_id: @ws2.display_id, observer_of: [], member_of: [],
              roles: [{ role_id: @view_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] }
          ]
        }
        user = add_test_esm_agent(@account, ws_info)
        log_in(user)
        @request.env['HTTP_AUTHORIZATION'] =
          ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
        @request.env['CONTENT_TYPE'] = 'application/json'
      end

      it 'should filter the records based on workspace_id' do
        get :index, controller_params(workspace_id: @ws1.display_id)

        response.status.should be_eql(200)
        res = JSON[response.body].with_indifferent_access[:contracts]
        res.size.should be_eql(1)
        res.first[:contract_number].should be_eql(@contract1.contract_number)
      end

      it 'should throw validation error for SQL injection' do
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        get :index, controller_params(workspace_id: '2 OR 1=1')
        assert_response 400
        expect(JSON.parse(response.body)['errors'].first['message']).to eq('It should be of type Integer')
      end

      it 'should return records from user accessible workspaces if workspace id is passed as 0 ' do
        get :index, controller_params(workspace_id: 0)

        response.status.should be_eql(200)
        res = JSON[response.body].with_indifferent_access[:contracts]
        ws_ids = res.map { |rec| rec['workspace_id'] }
        expect(ws_ids.sort == [@ws1.display_id, @ws2.display_id].sort).to be(true)
      end
    end
  end
end
