# frozen_string_literal: true

# `--tag type:request` loads only integration_spec_helper via spec_helper_selector.
require 'integration_spec_helper'

RSpec.describe 'API ESM Agents', type: :request do
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentGroupApiHelper
  include Integration::WorkspaceApiHelper

  before_all do
    @account = make_account_current

    ws1 = @account.workspaces.create!(
      name: "esm_ws1_#{SecureRandom.hex(4)}",
      state: Workspace::WORKSPACE_STATE[:active],
      template_type: Workspace::TEMPLATE_TYPE[:it],
      primary: false
    )
    ws2 = @account.workspaces.create!(
      name: "esm_ws2_#{SecureRandom.hex(4)}",
      state: Workspace::WORKSPACE_STATE[:active],
      template_type: Workspace::TEMPLATE_TYPE[:it],
      primary: false
    )
    @ws_ids = [ws1.display_id, ws2.display_id]

    @grp_ids = []
    2.times do
      @ws_ids.each do |ws_display_id|
        g = @account.groups.create!(
          name: "grp_#{SecureRandom.hex(5)}",
          workspace_id: ws_display_id
        )
        @grp_ids << g.id
      end
    end

    @workspaceadmin_role_id = @account.roles.find_or_create_by!(name: 'Workspace Admin').id
    @agent_role_id_it = @account.roles.find_by!(name: 'IT Supervisor').id

    @account.clear_workspaces_from_cache
  end

  let(:admin_user) { User.find_by!(email: 'sample@freshservice.com') }

  before do
    @account.make_current
    headers['Authorization'] = generate_authorization_header(admin_user)
  end

  after(:all) do
    @account&.make_current
    @account&.groups&.where(id: @grp_ids)&.destroy_all
    @account&.workspaces&.where(display_id: @ws_ids)&.destroy_all
    @account&.clear_workspaces_from_cache
    Account.reset_current_account
    Workspace.reset_current
  end

  describe 'POST /api/v2/agents' do
    it 'creates an agent with member_of, observer_of, workspace_ids, and roles', testID: '61625635' do
      email = esm_unique_agent_email
      fields = esm_agent_sample_params(
        email: email,
        workspace_ids: @ws_ids,
        member_of: @grp_ids[0..1],
        observer_of: @grp_ids[2..3]
      )
      roles = [
        { role_id: @workspaceadmin_role_id, assignment_scope: 'entire_helpdesk', workspace_id: @ws_ids[0] },
        { role_id: @agent_role_id_it, assignment_scope: 'entire_helpdesk', workspace_id: @ws_ids[1] }
      ]
      result = create_agent_v2_with_body(roles: roles, headers: headers, **fields)
      expect(response).to have_http_status(:created)
      result = result['agent']

      fields.each_key do |field|
        next if %i[roles workspace_ids member_of observer_of].include?(field)

        expect(result[field.to_s]).to eq(fields[field])
      end

      expect(result['workspace_ids']).to match_array(@ws_ids)
      expect(result['member_of']).to match_array(fields[:member_of])
      expect(result['observer_of']).to match_array(fields[:observer_of])

      actual_roles = result.fetch('roles')
      expect(actual_roles.size).to eq(roles.size),
        "expected #{roles.size} roles, got #{actual_roles.inspect}"
      roles.each do |exp|
        wid = exp[:workspace_id]
        actual = actual_roles.find { |r| r['workspace_id'] == wid }
        expect(actual).to be_present,
          "expected a role for workspace_id=#{wid} in #{actual_roles.inspect}"
        expect(actual['role_id']).to eq(exp[:role_id])
        expect(actual['assignment_scope']).to eq(exp[:assignment_scope])
        expect(actual['groups']).to eq(exp.fetch(:groups, []))
      end
    end

    it 'maps the agent to all workspaces in workspace_ids', testID: '61625636' do
      email = esm_unique_agent_email
      fields = esm_agent_sample_params(email: email, workspace_ids: @ws_ids)
      map_roles = [
        { role_id: @workspaceadmin_role_id, assignment_scope: 'entire_helpdesk', workspace_id: @ws_ids[0] },
        { role_id: @agent_role_id_it, assignment_scope: 'entire_helpdesk', workspace_id: @ws_ids[1] }
      ]
      result = create_agent_v2_with_body(roles: map_roles, headers: headers, **fields)
      expect(response).to have_http_status(:created)
      result = result['agent']

      expect(result['workspace_ids']).to match_array(@ws_ids)
    end

    it 'returns validation error for invalid workspace_ids', testID: '61625637' do
      bad_id = rand(50_000..99_999)
      email = esm_unique_agent_email
      fields = esm_agent_sample_params(email: email, workspace_ids: [bad_id])
      result = create_agent_v2_with_body(
        roles: [{ role_id: @agent_role_id_it, assignment_scope: 'entire_helpdesk' }],
        headers: headers,
        **fields
      )

      expect(response).to have_http_status(:bad_request)
      expect(result['description']).to eq(I18n.t('errors.messages.validation_failure'))
      err = result['errors'].find { |e| e['field'] == 'workspace_ids' }
      expect(err).to be_present
      expect(err['message']).to eq(
        I18n.t('errors.messages.workspaces_not_present', workspace_ids: [bad_id])
      )
      expect(err['code']).to eq('invalid_value')
    end

    it 'returns error when member_of references a group outside workspace_ids', testID: '61625638' do
      email = esm_unique_agent_email
      fields = esm_agent_sample_params(
        email: email,
        workspace_ids: [@ws_ids[0]],
        member_of: [@grp_ids[1]]
      )
      result = create_agent_v2_with_body(
        roles: [{ role_id: @agent_role_id_it, assignment_scope: 'entire_helpdesk' }],
        headers: headers,
        **fields
      )

      expect(response).to have_http_status(:bad_request)
      expect(result['description']).to eq(I18n.t('errors.messages.validation_failure'))
      err = result['errors'].find { |e| e['field'] == 'member_of' }
      expect(err).to be_present
      expect(err['code']).to eq('invalid_value')
    end

    it 'defaults role workspace_id to global and primary when omitted in roles', testID: '61625639' do
      email = esm_unique_agent_email
      fields = esm_agent_sample_params(email: email)
      roles = [
        { role_id: @workspaceadmin_role_id, assignment_scope: 'entire_helpdesk' },
        { role_id: @agent_role_id_it, assignment_scope: 'entire_helpdesk' }
      ]
      result = create_agent_v2_with_body(roles: roles, headers: headers, **fields)
      expect(response).to have_http_status(:created)
      result = result['agent']

      r_global = result['roles'].find { |r| r['workspace_id'] == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
      r_primary = result['roles'].find { |r| r['workspace_id'] == Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
      expect(r_global).to be_present
      expect(r_primary).to be_present
      expect(r_global['role_id']).to eq(@workspaceadmin_role_id)
      expect(r_global['assignment_scope']).to eq('entire_helpdesk')
      expect(r_global['groups']).to eq([])
      expect(r_primary['role_id']).to eq(@agent_role_id_it)
      expect(r_primary['assignment_scope']).to eq('entire_helpdesk')
      expect(r_primary['groups']).to eq([])
    end

    it 'returns validation error when roles.workspace_id is invalid', testID: '61625646' do
      bad_wid = rand(50_000..99_999)
      email = esm_unique_agent_email
      fields = esm_agent_sample_params(email: email)
      roles = [{ role_id: @workspaceadmin_role_id, assignment_scope: 'entire_helpdesk', workspace_id: bad_wid }]
      result = create_agent_v2_with_body(roles: roles, headers: headers, **fields)

      expect(response).to have_http_status(:bad_request)
      expect(result['description']).to eq(I18n.t('errors.messages.validation_failure'))
      err = result['errors'].find { |e| e['field'] == 'roles' }
      expect(err).to be_present
      expect(err['message']).to eq(I18n.t('errors.messages.workspace_not_present', workspace_id: bad_wid))
      expect(err['code']).to eq('invalid_value')
    end

    it 'rejects admin roles with non-entire_helpdesk assignment scope', testID: '61625640' do
      email = esm_unique_agent_email
      fields = esm_agent_sample_params(email: email)
      roles = [{ role_id: @workspaceadmin_role_id, assignment_scope: 'member_groups' }]
      result = create_agent_v2_with_body(roles: roles, headers: headers, **fields)

      expect(response).to have_http_status(:bad_request)
      expect(result['description']).to eq(I18n.t('errors.messages.validation_failure'))
      err = result['errors'].find { |e| e['field'] == 'roles' }
      expect(err).to be_present
      expect(err['message']).to eq(I18n.t('errors.messages.admin_role_in_non_global_scope'))
      expect(err['code']).to eq('invalid_value')
    end

    it 'returns error when specified_groups role groups do not match workspace', testID: '61625641' do
      email = esm_unique_agent_email
      fields = esm_agent_sample_params(email: email)
      roles = [
        {
          role_id: @agent_role_id_it,
          assignment_scope: 'specified_groups',
          groups: [@grp_ids[1]],
          workspace_id: @ws_ids[0]
        }
      ]
      result = create_agent_v2_with_body(roles: roles, headers: headers, **fields)

      expect(response).to have_http_status(:bad_request)
      expect(result['description']).to eq(I18n.t('errors.messages.validation_failure'))
      err = result['errors'].find { |e| e['field'] == 'roles' }
      expect(err).to be_present
      expect(err['code']).to eq('invalid_value')
    end

    it 'returns multiple validation errors for data role with workspace_id 1', testID: '61625642' do
      email = esm_unique_agent_email
      fields = esm_agent_sample_params(email: email)
      roles = [
        {
          role_id: @agent_role_id_it,
          assignment_scope: 'specified_groups',
          groups: [@grp_ids[1]],
          workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        }
      ]
      result = create_agent_v2_with_body(roles: roles, headers: headers, **fields)

      expect(response).to have_http_status(:bad_request)
      expect(result['description']).to eq(I18n.t('errors.messages.validation_failure'))
      role_msgs = result['errors'].filter_map { |e| e['message'] if e['field'] == 'roles' }
      expect(role_msgs).to include(
        I18n.t('errors.messages.invalid_list', list: @grp_ids[1].to_s),
        I18n.t('errors.messages.data_role_in_account_level_scope')
      )
    end
  end

  describe 'PUT /api/v2/agents/:id' do
    it 'replaces roles and workspace mappings on update', testID: '61625643' do
      email = esm_unique_agent_email
      create_fields = esm_agent_sample_params(email: email, workspace_ids: @ws_ids)
      create_roles = [
        { role_id: @workspaceadmin_role_id, assignment_scope: 'entire_helpdesk', workspace_id: @ws_ids[0] },
        { role_id: @agent_role_id_it, assignment_scope: 'entire_helpdesk', workspace_id: @ws_ids[1] }
      ]
      created = create_agent_v2_with_body(roles: create_roles, headers: headers, **create_fields)
      expect(response).to have_http_status(:created)
      update_id = created['agent']['id']

      update_fields = esm_agent_sample_params(email: email, workspace_ids: [@ws_ids[0]])
      update_roles = [{ role_id: @agent_role_id_it, assignment_scope: 'entire_helpdesk', workspace_id: @ws_ids[0] }]
      result = update_agent_v2(user_id: update_id, headers: headers, roles: update_roles, **update_fields)
      expect(response).to have_http_status(:ok)
      result = result['agent']

      actual_roles = result.fetch('roles')
      expect(actual_roles.size).to eq(update_roles.size),
        "expected #{update_roles.size} roles, got #{actual_roles.inspect}"
      update_roles.each do |exp|
        wid = exp[:workspace_id]
        actual = actual_roles.find { |r| r['workspace_id'] == wid }
        expect(actual).to be_present,
          "expected a role for workspace_id=#{wid} in #{actual_roles.inspect}"
        expect(actual['role_id']).to eq(exp[:role_id])
        expect(actual['assignment_scope']).to eq(exp[:assignment_scope])
        expect(actual['groups']).to eq(exp.fetch(:groups, []))
      end

      expect(result['first_name']).to eq(update_fields[:first_name])
      expect(result['workspace_ids']).to match_array(update_fields[:workspace_ids])
    end
  end

  describe 'GET /api/v2/agents/:id' do
    it 'returns workspace details on view', testID: '61625645' do
      email = esm_unique_agent_email
      fields = esm_agent_sample_params(email: email, workspace_ids: @ws_ids)
      roles = [
        { role_id: @workspaceadmin_role_id, assignment_scope: 'entire_helpdesk', workspace_id: @ws_ids[0] },
        { role_id: @agent_role_id_it, assignment_scope: 'entire_helpdesk', workspace_id: @ws_ids[1] }
      ]
      created = create_agent_v2_with_body(roles: roles, headers: headers, **fields)
      expect(response).to have_http_status(:created)
      created = created['agent']
      res = get_agent_v2(user_id: created['id'], headers: headers)
      expect(response).to have_http_status(:ok)
      res = res['agent']

      expect(res['workspace_ids']).to match_array(@ws_ids)
      expect(res['workspace_info'].map { |w| w['workspace_id'] }).to match_array(@ws_ids)

      actual_roles = res.fetch('roles')
      expect(actual_roles.size).to eq(roles.size),
        "expected #{roles.size} roles, got #{actual_roles.inspect}"
      roles.each do |exp|
        wid = exp[:workspace_id]
        actual = actual_roles.find { |r| r['workspace_id'] == wid }
        expect(actual).to be_present,
          "expected a role for workspace_id=#{wid} in #{actual_roles.inspect}"
        expect(actual['role_id']).to eq(exp[:role_id])
        expect(actual['assignment_scope']).to eq(exp[:assignment_scope])
        expect(actual['groups']).to eq(exp.fetch(:groups, []))
      end
    end
  end

  describe 'DELETE /api/v2/agents/:id and reactivate' do
    it 'clears group memberships on deactivate and preserves roles on reactivate', testID: '61625644' do
      email = esm_unique_agent_email
      fields = esm_agent_sample_params(
        email: email,
        workspace_ids: @ws_ids,
        member_of: [@grp_ids[0]],
        observer_of: [@grp_ids[2]]
      )
      roles = [
        { role_id: @workspaceadmin_role_id, assignment_scope: 'entire_helpdesk', workspace_id: @ws_ids[0] },
        { role_id: @agent_role_id_it, assignment_scope: 'entire_helpdesk', workspace_id: @ws_ids[1] }
      ]
      created = create_agent_v2_with_body(roles: roles, headers: headers, **fields)
      expect(response).to have_http_status(:created)
      created = created['agent']
      expected = get_agent_v2(user_id: created['id'], headers: headers)
      expect(response).to have_http_status(:ok)
      expected = expected['agent']

      delete_agent_v2(user_id: created['id'], headers: headers)
      expect(response).to have_http_status(:ok)
      deactivated = get_agent_v2(user_id: created['id'], headers: headers)
      expect(response).to have_http_status(:ok)
      deactivated = deactivated['agent']
      expect(deactivated['role_ids']).to match_array(expected['role_ids'])
      expect(deactivated['roles']).to match_array(expected['roles'])
      expect(deactivated['member_of']).to eq([])
      expect(deactivated['observer_of']).to eq([])
      expect(deactivated['workspace_ids']).to match_array(expected['workspace_ids'])

      reactivate_agent_v2(user_id: created['id'], headers: headers)
      expect(response).to have_http_status(:ok)
      reactivated = get_agent_v2(user_id: created['id'], headers: headers)
      expect(response).to have_http_status(:ok)
      reactivated = reactivated['agent']
      expect(reactivated['role_ids']).to match_array(expected['role_ids'])
      expect(reactivated['roles']).to match_array(expected['roles'])
      expect(reactivated['member_of']).to eq([])
      expect(reactivated['observer_of']).to eq([])
      expect(reactivated['workspace_ids']).to match_array(expected['workspace_ids'])
    end
  end

  describe 'workspace archival side effects on agents' do
    after do
      @account.make_current
      ws = @account.workspaces.find_by(display_id: @ws_ids[1])
      ws&.update!(state: Workspace::WORKSPACE_STATE[:active])
      @account.clear_workspaces_from_cache
    end

    it 'removes archived workspace from agent roles and workspace_ids', testID: '61722793' do
      email = esm_unique_agent_email
      fields = esm_agent_sample_params(email: email, workspace_ids: @ws_ids)
      roles = [
        { role_id: @workspaceadmin_role_id, assignment_scope: 'entire_helpdesk', workspace_id: @ws_ids[0] },
        { role_id: @agent_role_id_it, assignment_scope: 'entire_helpdesk', workspace_id: @ws_ids[1] }
      ]
      created = create_agent_v2_with_body(roles: roles, headers: headers, **fields)
      expect(response).to have_http_status(:created)
      agent_id = created.dig('agent', 'id')

      agent_before = get_agent_v2(user_id: agent_id, headers: headers)
      expect(response).to have_http_status(:ok)
      agent_before = agent_before['agent']
      expect(agent_before['workspace_ids']).to match_array(@ws_ids)

      ws_kept = @ws_ids[0]
      expected_workspace_info = agent_before['workspace_info'].find { |w| w['workspace_id'] == ws_kept }
      expected_role = agent_before['roles'].find { |r| r['workspace_id'] == ws_kept }
      expect(expected_workspace_info).to be_present
      expect(expected_role).to be_present

      @account.make_current
      @account.workspaces.find_by!(display_id: @ws_ids[1]).update!(state: Workspace::WORKSPACE_STATE[:archived])

      agent_after = get_agent_v2(user_id: agent_id, headers: headers)
      expect(response).to have_http_status(:ok)
      agent_after = agent_after['agent']
      expect(agent_after['workspace_ids']).to eq([ws_kept])
      expect(agent_after['workspace_info']).to eq([expected_workspace_info])
      expect(agent_after['roles']).to eq([expected_role])
    end
  end
end
