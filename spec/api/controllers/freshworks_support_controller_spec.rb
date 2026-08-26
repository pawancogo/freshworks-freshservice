# frozen_string_literal: true
require 'spec_helper'
RSpec.describe FreshworksSupportController, type: :controller, v2_controller: true do
  include RolesHelper
  include WorkspacesHelper

  before { setup }

  context 'Freshworks support access' do
    before(:each) do
      @account.enable_er_fw_support_mode!
      allow(Workspace).to receive(:single_workspace_mode).and_return(false)
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      @agent.make_current
    end

    def wrap_cname(params)
      { freshworks_support: params }
    end

    # Create Action
    it 'should not create freshworks support access without the required feature' do
      @account.clear_er_fw_support_mode!
      post :create, params: construct_params({}, get_params)[:params]
      expect(response).to have_http_status(403)
    end

    it 'should not create freshworks support with unpermitted parameters' do
      params = get_params.merge({sample_key: 'sample_value'})
      post :create, params: construct_params({}, params)[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern(:sample_key, nil, append_msg: 'Unexpected/invalid field in request', code: :invalid_field)])
    end

    it 'should not create freshworks support without an access end date' do
      post :create, params: construct_params({}, get_params.except(:access_end_date))[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern(:access_end_date, nil, append_msg: 'This field cannot be empty', code: :missing_field)])
    end

    it 'should not create freshworks support with an invalid access end date format' do
      params = get_params
      params[:access_end_date] = '10-11-205'
      post :create, params: construct_params({}, params)[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern(:access_end_date, nil, append_msg: "It should be a valid date in the 'combined date and time ISO8601' format", code: :invalid_value)])
    end

    it 'should not create freshworks support with a past access end date' do
      params = get_params
      params[:access_end_date] = 1.day.ago.iso8601
      post :create, params: construct_params({}, params)[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern(:access_end_date, nil, append_msg: 'End date must be between today and 30 days from now.', code: :invalid_value)])
    end

    it 'should not create freshworks support with an access end date beyond 30 days' do
      params = get_params
      params[:access_end_date] = 31.days.from_now.iso8601
      post :create, params: construct_params({}, params)[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern(:access_end_date, nil, append_msg: 'End date must be between today and 30 days from now.', code: :invalid_value)])
    end

    it 'should not create freshworks support with invalid data types' do
      params = get_params
      params[:active] = '1'
      params[:access_end_date] = 12345
      params[:account_wide_role_ids] = '12345'
      post :create, params: construct_params({}, params)[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([
        bad_request_error_pattern(:access_end_date, nil, append_msg: "It should be a valid date in the 'combined date and time ISO8601' format", code: :invalid_value),
        bad_request_error_pattern(:active, nil, append_msg: 'The value provided is of type String.It should be of type Boolean', code: :datatype_mismatch),
        bad_request_error_pattern(:account_wide_role_ids, nil, append_msg: 'The value provided is of type String.It should be of type Array', code: :datatype_mismatch)
      ])
    end

    it 'should not create freshworks support with invalid role or workspace IDs' do
      params = get_params
      invalid_id = 1234567890
      params[:account_wide_role_ids] = [invalid_id]
      params[:workspace_ids] = [invalid_id]
      params[:workspace_wide_role_ids] = [invalid_id]
      post :create, params: construct_params({}, params)[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([
        bad_request_error_pattern(:account_wide_role_ids, nil, append_msg: "There are no records matching the ids: '1234567890'", code: :invalid_value),
        bad_request_error_pattern(:workspace_ids, nil, append_msg: "There are no records matching the ids: '1234567890'", code: :invalid_value),
        bad_request_error_pattern(:workspace_wide_role_ids, nil, append_msg: "There are no records matching the ids: '1234567890'", code: :invalid_value)
      ])
    end

    it 'should not create freshworks support access without roles configuration' do
      params = { active: true,  access_end_date: 1.day.from_now.iso8601 }
      post :create, params: construct_params({}, params)[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern(:role_configuration, nil, append_msg: 'It should not be blank as this is a mandatory field', code: :invalid_value)])
    end

    it 'should not allow creation of freshworks support access if one already exists' do
      create_freshworks_support
      params = get_params
      post :create, params: construct_params({}, params)[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['message']).to eql('Freshworks Access is already set up for this account.')
    end

    it 'should create freshworks support access in single workspace mode' do
      allow(Workspace).to receive(:single_workspace_mode).and_return(true)
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
      params = get_params.except(:workspace_ids, :workspace_wide_role_ids)
      post :create, params: construct_params({}, params)[:params]
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      expected_response = {freshworks_support: freshworks_support_pattern(current_account.freshworks_support)[:freshworks_support].except(:workspace_ids, :workspace_wide_role_ids)}
      match_json(expected_response)
    end

    it 'should create freshworks support access in multi workspace mode' do
      params = get_params
      post :create, params: construct_params({}, params)[:params]
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      match_json(freshworks_support_pattern(current_account.freshworks_support))
    end

    it 'Should not allow a Freshworks support agent to create Freshworks access' do
      allow(@controller).to receive(:allowed_to_access?).and_return(true)
      user = add_test_agent(@account, { agent_type: Agent::FRESHWORKS_AGENT_TYPE })
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
      post :create, params: construct_params({}, get_params)[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['message']).to eql('Freshworks support agents are restricted from accessing Freshworks Access.')
    end

    # Update Action
    it 'should not able to update freshworks support access' do
      allow_any_instance_of(FreshworksSupport).to receive(:update).and_return(false)
      create_freshworks_support
      params = { access_end_date: 15.days.from_now.utc.iso8601, active: false }
      put :update, params: construct_params({}, params)[:params]
      expect(response).to have_http_status(500)
      match_json(message: "We're sorry, but something went wrong.")
    end

    it 'Should not allow a Freshworks support agent to update Freshworks access' do
      allow(@controller).to receive(:allowed_to_access?).and_return(true)
      user = add_test_agent(@account, { agent_type: Agent::FRESHWORKS_AGENT_TYPE })
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
      create_freshworks_support
      params = { access_end_date: 15.days.from_now.utc.iso8601, active: false }
      put :update, params: construct_params({}, params)[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['message']).to eql('Freshworks support agents are restricted from accessing Freshworks Access.')
    end

    it 'should not allow update if the end date has already expired' do
      create_freshworks_support({access_end_date: 1.day.ago.iso8601})
      params = {active: true}
      put :update, params: construct_params({}, params)[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern(:access_end_date, nil, append_msg: 'Extend the access end date to activate Freshworks Access.', code: :invalid_value)])
    end

    it 'should able to update freshworks support access' do
      create_freshworks_support
      params = { access_end_date: 15.days.from_now.utc.iso8601, active: false }
      put :update, params: construct_params({}, params)[:params]
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      res = JSON.parse(response.body)['freshworks_support']
      expect(res['access_end_date']).to eql(params[:access_end_date])
      expect(res['active']).to eql(params[:active])
    end

    it 'should able to enable freshworks support access' do
      create_freshworks_support({active: false})
      params = {active: true}
      put :update, params: construct_params({}, params)[:params]
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      res = JSON.parse(response.body)['freshworks_support']
      expect(res['active']).to eql(params[:active])
    end

    it 'should able to disable freshworks support access' do
      create_freshworks_support({active: true})
      params = {active: false}
      put :update, params: construct_params({}, params)[:params]
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      res = JSON.parse(response.body)['freshworks_support']
      expect(res['active']).to eql(params[:active])
    end

    it 'should forget freshworks support agents when freshworks access is disabled' do
      fw_agent = add_agent(@account, { email: "#{Time.now.to_i}@freshworks.com", agent_type: Agent::FRESHWORKS_AGENT_TYPE })
      create_freshworks_support({active: true})
      Sidekiq::Testing.inline! { put :update, params: construct_params({}, {active: false})[:params] }
      expect(fw_agent.reload.forgotten?).to be true
    end

    it 'should not forget non-freshworks support agents when freshworks access is disabled' do
      fw_agent = add_agent(@account, { agent_type: Agent::FRESHWORKS_AGENT_TYPE })
      create_freshworks_support({active: true})
      Sidekiq::Testing.inline! { put :update, params: construct_params({}, {active: false})[:params] }
      expect(fw_agent.reload.forgotten?).to be false
    end

    it 'should not forget freshworks support agents if required feature is disabled' do
      allow(controller).to receive(:requires_feature).and_return(true)
      @account.clear_er_fw_support_mode!
      fw_agent = add_agent(@account, { email: "#{Time.now.to_i}@freshworks.com", agent_type: Agent::FRESHWORKS_AGENT_TYPE })
      create_freshworks_support({active: true})
      Sidekiq::Testing.inline! { put :update, params: construct_params({}, {active: false})[:params] }
      expect(fw_agent.reload.forgotten?).to be false
    end

    it 'should not forget freshworks support agents if an exception occurs' do
      allow_any_instance_of(User).to receive(:make_customer).and_raise(StandardError)
      fw_agent = add_agent(@account, { email: "#{Time.now.to_i}@freshworks.com", agent_type: Agent::FRESHWORKS_AGENT_TYPE })
      create_freshworks_support({active: true})
      Sidekiq::Testing.inline! { put :update, params: construct_params({}, {active: false})[:params] }
      expect(fw_agent.reload.forgotten?).to be false
    end

    it 'should not update freshworks support agent roles if required feature is disabled' do
      fw_agent = add_agent(@account, { agent_type: Agent::FRESHWORKS_AGENT_TYPE })
      pri_fw_agent_roles = fw_agent.user_roles.map(&:role_id)
      allow(controller).to receive(:requires_feature).and_return(true)
      @account.clear_er_fw_support_mode!
      create_freshworks_support({active: true})
      admin_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:admin_tasks], role_type: Role::ROLE_TYPES[:admin])
      params = {
        account_wide_role_ids: [admin_role.id]
      }
      Sidekiq::Testing.inline! { put :update, params: construct_params({}, params)[:params] }
      curr_fw_agent_roles = fw_agent.reload.user_roles.map(&:role_id)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(curr_fw_agent_roles).to eq(pri_fw_agent_roles)
    end

    it 'should not update freshworks support agent roles if an exception occurs' do
      fw_agent = add_agent(@account, { agent_type: Agent::FRESHWORKS_AGENT_TYPE })
      pri_fw_agent_roles = fw_agent.user_roles.map(&:role_id)
      allow_any_instance_of(UpdateFreshworksSupportAgentRoles).to receive(:update_account_wide_role).and_raise(StandardError)
      create_freshworks_support({active: true})
      admin_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:admin_tasks], role_type: Role::ROLE_TYPES[:admin])
      params = {
        account_wide_role_ids: [admin_role.id]
      }
      Sidekiq::Testing.inline! { put :update, params: construct_params({}, params)[:params] }
      curr_fw_agent_roles = fw_agent.reload.user_roles.map(&:role_id)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(curr_fw_agent_roles).to eq(pri_fw_agent_roles)
    end

    it 'should not update freshworks support agent roles when roles hash is empty' do
      allow_any_instance_of(UpdateFreshworksSupportAgentRoles).to receive(:generate_workspace_wide_roles_hash).and_return([])
      allow_any_instance_of(UpdateFreshworksSupportAgentRoles).to receive(:unmap_workspaces).and_return('')
      fw_agent = add_agent(@account, { agent_type: Agent::FRESHWORKS_AGENT_TYPE })
      pri_fw_agent_roles = fw_agent.user_roles.map(&:role_id)
      create_freshworks_support({active: true})
      workspace = create_workspace({name: Faker::Name.name})
      data_role = create_role(name: Faker::Name.name, privilege_list: [:mange_tickets], role_type: Role::ROLE_TYPES[:data])
      params = {
        workspace_ids: [workspace.display_id],
        workspace_wide_role_ids: [data_role.id]
      }
      Sidekiq::Testing.inline! { put :update, params: construct_params({}, params)[:params] }
      curr_fw_agent_roles = fw_agent.reload.user_roles.map(&:role_id)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(curr_fw_agent_roles).to eq(pri_fw_agent_roles)
    end

    it 'should not update freshworks support agent roles when freshworks access configuration is not present' do
      fw_agent = add_agent(@account, { agent_type: Agent::FRESHWORKS_AGENT_TYPE })
      pri_fw_agent_roles = fw_agent.user_roles.map(&:role_id)
      create_freshworks_support({active: true})
      allow_any_instance_of(Account).to receive(:freshworks_support).and_return(@account.freshworks_support, nil)
      admin_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:admin_tasks], role_type: Role::ROLE_TYPES[:admin])
      params = {
        account_wide_role_ids: [admin_role.id]
      }
      Sidekiq::Testing.inline! { put :update, params: construct_params({}, params)[:params] }
      curr_fw_agent_roles = fw_agent.reload.user_roles.map(&:role_id)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(curr_fw_agent_roles).to eq(pri_fw_agent_roles)
    end

    it 'should not update freshworks support agent roles when freshworks access role configuration is not changed' do
      fw_agent = add_agent(@account, { agent_type: Agent::FRESHWORKS_AGENT_TYPE })
      pri_fw_agent_roles = fw_agent.user_roles.map(&:role_id)
      create_freshworks_support({active: true})
      allow_any_instance_of(FreshworksSupport).to receive(:previous_changes).and_return({role_configuration: [{}, {}]})
      create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:admin_tasks], role_type: Role::ROLE_TYPES[:admin])
      Sidekiq::Testing.inline! { put :update, params: construct_params({}, {active: false})[:params] }
      curr_fw_agent_roles = fw_agent.reload.user_roles.map(&:role_id)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(curr_fw_agent_roles).to eq(pri_fw_agent_roles)
    end

    it 'updates freshworks support agent roles when freshworks access role configuration changes' do
      fw_agent = add_agent(@account, { agent_type: Agent::FRESHWORKS_AGENT_TYPE })
      create_freshworks_support({active: true})
      admin_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:admin_tasks], role_type: Role::ROLE_TYPES[:admin])
      workspace = create_workspace({name: Faker::Name.name})
      data_role = create_role(name: Faker::Name.name, privilege_list: [:mange_tickets], role_type: Role::ROLE_TYPES[:data])
      params = {
        account_wide_role_ids: [admin_role.id],
        workspace_ids: [workspace.display_id],
        workspace_wide_role_ids: [data_role.id]
      }
      Sidekiq::Testing.inline! { put :update, params: construct_params({}, params)[:params] }
      curr_fw_agent_roles = fw_agent.reload.user_roles.map(&:role_id)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(curr_fw_agent_roles).to include(admin_role.id, data_role.id)
    end

    it 'updates freshworks support agent roles when freshworks access workspace wide role configuration changes' do
      fw_agent = add_agent(@account, { agent_type: Agent::FRESHWORKS_AGENT_TYPE })
      create_freshworks_support({active: true})
      workspace = create_workspace({name: Faker::Name.name})
      data_role = create_role(name: Faker::Name.name, privilege_list: [:mange_tickets], role_type: Role::ROLE_TYPES[:data])
      params = {
        workspace_ids: [workspace.display_id],
        workspace_wide_role_ids: [data_role.id]
      }
      Sidekiq::Testing.inline! { put :update, params: construct_params({}, params)[:params] }
      curr_fw_agent_roles = fw_agent.reload.user_roles.map(&:role_id)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(curr_fw_agent_roles).to include(data_role.id)
    end

    it 'updates freshworks support agent roles when freshworks access role configuration changes in single workspace mode' do
      allow(Workspace).to receive(:single_workspace_mode).and_return(true)
      fw_agent = add_agent(@account, { agent_type: Agent::FRESHWORKS_AGENT_TYPE })
      create_freshworks_support({active: true})
      admin_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:admin_tasks], role_type: Role::ROLE_TYPES[:admin])
      data_role = create_role(name: Faker::Name.name, privilege_list: [:mange_tickets], role_type: Role::ROLE_TYPES[:data])
      params = {
        account_wide_role_ids: [admin_role.id, data_role.id]
      }
      Sidekiq::Testing.inline! { put :update, params: construct_params({}, params)[:params] }
      curr_fw_agent_roles = fw_agent.reload.user_roles.map(&:role_id)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(curr_fw_agent_roles).to include(admin_role.id, data_role.id)
    end

    it 'updates freshworks support agent roles when freshworks access role configuration(data role) changes in single workspace mode' do
      allow(Workspace).to receive(:single_workspace_mode).and_return(true)
      fw_agent = add_agent(@account, { agent_type: Agent::FRESHWORKS_AGENT_TYPE })
      create_freshworks_support({active: true})
      data_role = create_role(name: Faker::Name.name, privilege_list: [:mange_tickets], role_type: Role::ROLE_TYPES[:data])
      params = {
        account_wide_role_ids: [data_role.id]
      }
      Sidekiq::Testing.inline! { put :update, params: construct_params({}, params)[:params] }
      curr_fw_agent_roles = fw_agent.reload.user_roles.map(&:role_id)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(curr_fw_agent_roles).to include(data_role.id)
    end

    # Show Action
    it 'should return 404 if there is no configuration' do
      get :show, params: construct_params({})[:params]
      expect(response).to have_http_status(404)
    end

    it 'should able to view the configuration' do
      create_freshworks_support
      get :show, params: construct_params({})[:params]
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end

    # Delete Action
    it 'should able to delete freshworks support access' do
      create_freshworks_support
      delete :destroy, params: construct_params({})[:params]
      expect(response).to have_http_status(204)
    end
  end

  private

  def create_freshworks_support(options = {})
    @account.create_freshworks_support(get_params(options))
  end

  def get_params(options = {})
    {
      active: options.fetch(:active, true),
      access_end_date: options.fetch(:access_end_date, 1.day.from_now.iso8601),
      account_wide_role_ids: [@account.roles.admin_roles.first.id],
      workspace_ids: [@account.workspaces.visible.last.display_id],
      workspace_wide_role_ids: [@account.roles.first.id]
    }
  end

  def freshworks_support_pattern(fw_support)
    {
      freshworks_support: {
        id: fw_support.id,
        access_end_date: fw_support.access_end_date,
        active: fw_support.active,
        account_wide_role_ids: fw_support.account_wide_role_ids,
        workspace_ids: fw_support.workspace_ids,
        workspace_wide_role_ids: fw_support.workspace_wide_role_ids,
        created_by: fw_support.created_by,
        updated_by: fw_support.updated_by,
        created_at: fw_support.created_at,
        updated_at: fw_support.updated_at
      }
    }
  end
end
