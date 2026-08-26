# frozen_string_literal: true

# Source: freshservice_automation/spec/ESM/api_private/support_portal/support_portal_private_api_spec.rb
# ESM squad: LOTR
# Controller: Support::V2::UsersController#index
# Route: GET /support/v2/users
#   (under `namespace :support > namespace :v2 > constraints Support::V2Path::JsonRequests`)
# Auth: Authlogic session cookie (agents and requesters both permitted; non-logged-in → 401)
#
# testId → it-block mapping:
#   61676800 → "agent: returns all active agents with meta when agents=true (no group/CAB)"
#   61676800 → "agent: group_ids reflect member_of groups and CAB; observer_of groups excluded"
#   61676801 → "agent: returns empty list when agents param is absent"
#   61676802 → "agent: agents=true + group_id returns only agents in that agent group"
#   61676803 → "agent: agents=true + group_id (CAB id) returns only agents in that CAB"
#   61676804 → "agent: group_id alone returns agents in the group (agents param not needed)"
#   61676805 → "agent: group_id (CAB id) alone returns agents in that CAB"
#   61676806 → "agent: invalid group_id returns empty list"
#   61676807 → "agent: per_page limits entries per page (meta.per_page respected)"
#   61676807 → "agent: page param returns correct page slice and meta.current_page"
#   61676807 → "agent: page=2 + per_page=1 returns second page entry"
#   61676809 → "requester: returns all active agents with meta when agents=true"
#   61676810 → "requester: returns empty list when agents param is absent"
#   61676811 → "requester: agents=true + group_id returns only agents in that agent group"
#   61676812 → "requester: agents=true + group_id (CAB id) returns only agents in that CAB"
#   61676813 → "requester: group_id alone returns agents in the group"
#   61676814 → "requester: group_id (CAB id) alone returns agents in that CAB"
#   61676815 → "requester: invalid group_id returns empty list"
#   61676816 → "requester: per_page and page parameters return correct subsets"
#   61676818 → "non-logged-in: returns 401 with error message"

RSpec.describe 'Support Portal – Users private API (v2)', type: :request do
  include Integration::Portal::SupportPortalUsersApiHelper
  include Integration::UserManagement::AgentApiHelper
  include Integration::Admin::CabApiHelper

  before_all do
    @account = make_account_current
  end

  before do
    @account.make_current
  end

  let(:headers) do
    { 'CONTENT_TYPE' => 'application/json', 'ACCEPT' => 'application/json' }
  end

  let(:admin_user) { User.find_by!(email: 'sample@freshservice.com') }

  # Admin API headers (Basic Auth) used to set up data via the private/v2 APIs.
  let(:admin_api_headers) { headers.merge('Authorization' => generate_authorization_header(admin_user)) }

  # ──────────────────────────────────────────────────────────────────────────
  # Shared helpers
  # ──────────────────────────────────────────────────────────────────────────

  # Create a fresh agent group using FactoryBot.
  def make_group
    create(:group)
  end

  # Create a CAB and add +member+ as a non-observer CAB member.
  # Requires itil_modules feature to be enabled beforehand.
  #
  # @return [Hash] The 'cab' hash from the API response (includes 'id')
  def make_cab_with_member(member: admin_user)
    create_cab_via_api!(
      admin_user: admin_user,
      headers:    admin_api_headers,
      add_members: [member.id]
    )
  end

  # Locate the entry for +user+ inside the response users array.
  def find_user_entry(result, user)
    result['users'].find { |u| u['id'] == user.id }
  end

  # ──────────────────────────────────────────────────────────────────────────
  # context: agent authentication
  # ──────────────────────────────────────────────────────────────────────────

  context 'when authenticated as an agent' do
    # ── 61676800 (step 1): all active agents, no group memberships ──────────
    it 'returns all active agents with correct structure when agents=true and no group filter',
       testID: '61676800' do
      # Remove any leftover memberships for a clean baseline
      AgentGroup.where(user_id: admin_user.id).delete_all

      result = list_support_portal_users(user: admin_user, params: { agents: true })

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to include('application/json')

      admin_entry = find_user_entry(result, admin_user)
      aggregate_failures 'agent entry and meta' do
        expect(admin_entry).to be_present
        expect(admin_entry['agent']).to eq(true)
        expect(admin_entry['email']).to eq(admin_user.email)
        expect(admin_entry['group_ids']).to eq([])
        expect(result['meta']['current_page']).to eq(1)
        expect(result['meta']['per_page']).to eq(100)
        expect(result['meta']['total_pages']).to be >= 1
        expect(result['meta']['total_entries']).to be >= 1
      end
    end

    # ── 61676800 (step 2): agents in groups and a CAB ────────────────────────
    it 'includes member_of group and CAB ids in group_ids but excludes observer_of groups',
       testID: '61676800' do
      enable_feature(:itil_modules)
      group1 = make_group
      group2 = make_group
      add_agent_as_group_member(user: admin_user, group: group1)
      add_agent_as_group_observer(user: admin_user, group: group2)
      cab = make_cab_with_member(member: admin_user)

      result = list_support_portal_users(user: admin_user, params: { agents: true })

      expect(response).to have_http_status(:ok)
      admin_entry = find_user_entry(result, admin_user)
      aggregate_failures 'group_ids include member groups and CAB; exclude observer group' do
        expect(admin_entry).to be_present
        expect(admin_entry['group_ids']).to include(group1.id, cab['id'])
        expect(admin_entry['group_ids']).not_to include(group2.id)
        expect(result['meta']['current_page']).to eq(1)
        expect(result['meta']['per_page']).to eq(100)
      end
    end

    # ── 61676801 ─────────────────────────────────────────────────────────────
    it 'returns empty users list when agents param is absent',
       testID: '61676801' do
      result = list_support_portal_users(user: admin_user, params: {})

      expect(response).to have_http_status(:ok)
      aggregate_failures 'empty result with correct meta' do
        expect(result['users']).to eq([])
        expect(result['meta']['current_page']).to eq(1)
        expect(result['meta']['per_page']).to eq(100)
        expect(result['meta']['total_pages']).to eq(1)
        expect(result['meta']['total_entries']).to eq(0)
      end
    end

    # ── 61676802 ─────────────────────────────────────────────────────────────
    it 'returns only agents in the specified agent group when agents=true and group_id passed',
       testID: '61676802' do
      enable_feature(:itil_modules)
      group1 = make_group
      cab    = make_cab_with_member(member: admin_user)
      add_agent_as_group_member(user: admin_user, group: group1)

      result = list_support_portal_users(
        user:   admin_user,
        params: { agents: true, group_id: group1.id }
      )

      expect(response).to have_http_status(:ok)
      aggregate_failures 'filtered to group members only' do
        expect(result['users'].size).to eq(1)
        admin_entry = result['users'].first
        expect(admin_entry['id']).to eq(admin_user.id)
        # group_ids includes both the agent group and the CAB (both are non-observer AgentGroup rows)
        expect(admin_entry['group_ids']).to include(group1.id, cab['id'])
        expect(result['meta']['total_entries']).to eq(1)
      end
    end

    # ── 61676803 ─────────────────────────────────────────────────────────────
    it 'returns only agents in the specified CAB when agents=true and CAB id passed as group_id',
       testID: '61676803' do
      enable_feature(:itil_modules)
      group1 = make_group
      add_agent_as_group_member(user: admin_user, group: group1)
      cab = make_cab_with_member(member: admin_user)

      result = list_support_portal_users(
        user:   admin_user,
        params: { agents: true, group_id: cab['id'] }
      )

      expect(response).to have_http_status(:ok)
      aggregate_failures 'filtered to CAB members only' do
        expect(result['users'].size).to eq(1)
        admin_entry = result['users'].first
        expect(admin_entry['id']).to eq(admin_user.id)
        expect(admin_entry['group_ids']).to include(group1.id, cab['id'])
        expect(result['meta']['total_entries']).to eq(1)
      end
    end

    # ── 61676804 ─────────────────────────────────────────────────────────────
    it 'returns agents in the group when only group_id is passed (agents param absent)',
       testID: '61676804' do
      group1 = make_group
      add_agent_as_group_member(user: admin_user, group: group1)

      result = list_support_portal_users(
        user:   admin_user,
        params: { group_id: group1.id }
      )

      expect(response).to have_http_status(:ok)
      aggregate_failures 'group filter works without agents param' do
        expect(result['users'].size).to eq(1)
        admin_entry = result['users'].first
        expect(admin_entry['id']).to eq(admin_user.id)
        expect(admin_entry['group_ids']).to include(group1.id)
        expect(result['meta']['total_entries']).to eq(1)
      end
    end

    # ── 61676805 ─────────────────────────────────────────────────────────────
    it 'returns agents in the CAB when only CAB id is passed as group_id (agents param absent)',
       testID: '61676805' do
      enable_feature(:itil_modules)
      cab = make_cab_with_member(member: admin_user)

      result = list_support_portal_users(
        user:   admin_user,
        params: { group_id: cab['id'] }
      )

      expect(response).to have_http_status(:ok)
      aggregate_failures 'CAB filter works without agents param' do
        expect(result['users'].size).to eq(1)
        admin_entry = result['users'].first
        expect(admin_entry['id']).to eq(admin_user.id)
        expect(admin_entry['group_ids']).to include(cab['id'])
        expect(result['meta']['total_entries']).to eq(1)
      end
    end

    # ── 61676806 ─────────────────────────────────────────────────────────────
    it 'returns empty list when a non-existent group_id is passed',
       testID: '61676806' do
      result = list_support_portal_users(
        user:   admin_user,
        params: { group_id: 0 }
      )

      expect(response).to have_http_status(:ok)
      aggregate_failures 'empty result with correct meta' do
        expect(result['users']).to eq([])
        expect(result['meta']['current_page']).to eq(1)
        expect(result['meta']['per_page']).to eq(100)
        expect(result['meta']['total_pages']).to eq(1)
        expect(result['meta']['total_entries']).to eq(0)
      end
    end

    # ── 61676807 ─────────────────────────────────────────────────────────────
    context 'pagination' do
      # Set up a group with exactly 2 agents so pagination is predictable.
      let(:pag_group) { make_group }
      let(:second_agent_data) do
        it_agent_role_id = Account.current.roles.find_by(name: 'IT Agent')&.id
        ws_id = Account.current.workspaces.find_by(primary: true)&.display_id || 1
        Sidekiq::Testing.fake! do
          create_agent(
            email:      "agent2_#{SecureRandom.hex(4)}@pag.freshservice.com",
            first_name: 'Pag Agent Two',
            roles:      [{ role_id: it_agent_role_id, assignment_scope: 'entire_helpdesk',
                           workspace_id: ws_id }],
            headers:    admin_api_headers
          )
        end
      end
      let(:second_agent) { User.find(second_agent_data['agent']['id']) }

      before do
        pag_group # ensure group is created
        add_agent_as_group_member(user: admin_user, group: pag_group)
        second_agent # trigger creation
        add_agent_as_group_member(user: second_agent, group: pag_group)
      end

      it 'per_page limits the number of agents returned and meta reflects the value',
         testID: '61676807' do
        result = list_support_portal_users(
          user:   admin_user,
          params: { agents: true, group_id: pag_group.id, per_page: 1 }
        )

        expect(response).to have_http_status(:ok)
        aggregate_failures 'per_page=1 pagination meta' do
          expect(result['users'].size).to eq(1)
          expect(result['meta']['current_page']).to eq(1)
          expect(result['meta']['per_page']).to eq(1)
          expect(result['meta']['total_pages']).to eq(2)
          expect(result['meta']['total_entries']).to eq(2)
        end
      end

      it 'page param returns correct slice and meta.current_page matches',
         testID: '61676807' do
        result_p1 = list_support_portal_users(
          user:   admin_user,
          params: { agents: true, group_id: pag_group.id, page: 1, per_page: 1 }
        )
        expect(response).to have_http_status(:ok)
        expect(result_p1['meta']['current_page']).to eq(1)
        expect(result_p1['users'].size).to eq(1)

        result_p2 = list_support_portal_users(
          user:   admin_user,
          params: { agents: true, group_id: pag_group.id, page: 2, per_page: 1 }
        )
        expect(response).to have_http_status(:ok)
        aggregate_failures 'page 2 returns a different agent' do
          expect(result_p2['meta']['current_page']).to eq(2)
          expect(result_p2['meta']['per_page']).to eq(1)
          expect(result_p2['meta']['total_pages']).to eq(2)
          expect(result_p2['meta']['total_entries']).to eq(2)
          expect(result_p2['users'].size).to eq(1)
          expect(result_p2['users'].first['id']).not_to eq(result_p1['users'].first['id'])
        end
      end
    end
  end

  # ──────────────────────────────────────────────────────────────────────────
  # context: requester authentication
  # ──────────────────────────────────────────────────────────────────────────

  context 'when authenticated as a requester' do
    # Use FactoryBot so the user has a valid persistence_token (required by generate_cookie)
    # and avoids an API call that would clear Account.current.
    let(:requester_user) { create(:user) }

    # Force eager creation while Account.current is still set by the outer before hook.
    # Without this, tests that make API calls first (e.g. make_cab_with_member) would
    # clear Account.current before the lazy let evaluates, causing factory failures.
    before { requester_user }

    # ── 61676809 ─────────────────────────────────────────────────────────────
    it 'returns all active agents with correct structure when agents=true and no group filter',
       testID: '61676809' do
      AgentGroup.where(user_id: admin_user.id).delete_all

      result = list_support_portal_users(user: requester_user, params: { agents: true })

      expect(response).to have_http_status(:ok)
      admin_entry = find_user_entry(result, admin_user)
      aggregate_failures 'agent entry visible to requester; requester itself absent' do
        expect(admin_entry).to be_present
        expect(admin_entry['agent']).to eq(true)
        expect(admin_entry['group_ids']).to eq([])
        expect(result['meta']['current_page']).to eq(1)
        expect(result['meta']['per_page']).to eq(100)
        expect(result['users'].none? { |u| u['id'] == requester_user.id }).to eq(true)
      end
    end

    it 'includes correct group_ids for agents visible to a requester',
       testID: '61676809' do
      enable_feature(:itil_modules)
      group1 = make_group
      group2 = make_group
      add_agent_as_group_member(user: admin_user, group: group1)
      add_agent_as_group_observer(user: admin_user, group: group2)
      cab = make_cab_with_member(member: admin_user)

      result = list_support_portal_users(user: requester_user, params: { agents: true })

      expect(response).to have_http_status(:ok)
      admin_entry = find_user_entry(result, admin_user)
      aggregate_failures do
        expect(admin_entry['group_ids']).to include(group1.id, cab['id'])
        expect(admin_entry['group_ids']).not_to include(group2.id)
      end
    end

    # ── 61676810 ─────────────────────────────────────────────────────────────
    it 'returns empty list when agents param is absent',
       testID: '61676810' do

      result = list_support_portal_users(user: requester_user, params: {})

      expect(response).to have_http_status(:ok)
      aggregate_failures do
        expect(result['users']).to eq([])
        expect(result['meta']['current_page']).to eq(1)
        expect(result['meta']['per_page']).to eq(100)
        expect(result['meta']['total_pages']).to eq(1)
        expect(result['meta']['total_entries']).to eq(0)
      end
    end

    # ── 61676811 ─────────────────────────────────────────────────────────────
    it 'returns only agents in the specified group when agents=true and group_id passed',
       testID: '61676811' do
      enable_feature(:itil_modules)
      group1 = make_group
      cab    = make_cab_with_member(member: admin_user)
      add_agent_as_group_member(user: admin_user, group: group1)

      result = list_support_portal_users(
        user:   requester_user,
        params: { agents: true, group_id: group1.id }
      )

      expect(response).to have_http_status(:ok)
      aggregate_failures do
        expect(result['users'].size).to eq(1)
        expect(result['users'].first['id']).to eq(admin_user.id)
        expect(result['users'].first['group_ids']).to include(group1.id, cab['id'])
        expect(result['meta']['total_entries']).to eq(1)
      end
    end

    # ── 61676812 ─────────────────────────────────────────────────────────────
    it 'returns only agents in the specified CAB when agents=true and CAB id passed as group_id',
       testID: '61676812' do
      enable_feature(:itil_modules)
      group1 = make_group
      add_agent_as_group_member(user: admin_user, group: group1)
      cab = make_cab_with_member(member: admin_user)

      result = list_support_portal_users(
        user:   requester_user,
        params: { agents: true, group_id: cab['id'] }
      )

      expect(response).to have_http_status(:ok)
      aggregate_failures do
        expect(result['users'].size).to eq(1)
        expect(result['users'].first['id']).to eq(admin_user.id)
        expect(result['users'].first['group_ids']).to include(group1.id, cab['id'])
        expect(result['meta']['total_entries']).to eq(1)
      end
    end

    # ── 61676813 ─────────────────────────────────────────────────────────────
    it 'returns agents in the group when only group_id is passed',
       testID: '61676813' do
      group1 = make_group
      add_agent_as_group_member(user: admin_user, group: group1)

      result = list_support_portal_users(
        user:   requester_user,
        params: { group_id: group1.id }
      )

      expect(response).to have_http_status(:ok)
      aggregate_failures do
        expect(result['users'].size).to eq(1)
        expect(result['users'].first['id']).to eq(admin_user.id)
        expect(result['users'].first['group_ids']).to include(group1.id)
        expect(result['meta']['total_entries']).to eq(1)
      end
    end

    # ── 61676814 ─────────────────────────────────────────────────────────────
    it 'returns agents in the CAB when only CAB id is passed as group_id',
       testID: '61676814' do
      enable_feature(:itil_modules)
      cab = make_cab_with_member(member: admin_user)

      result = list_support_portal_users(
        user:   requester_user,
        params: { group_id: cab['id'] }
      )

      expect(response).to have_http_status(:ok)
      aggregate_failures do
        expect(result['users'].size).to eq(1)
        expect(result['users'].first['id']).to eq(admin_user.id)
        expect(result['users'].first['group_ids']).to include(cab['id'])
        expect(result['meta']['total_entries']).to eq(1)
      end
    end

    # ── 61676815 ─────────────────────────────────────────────────────────────
    it 'returns empty list when a non-existent group_id is passed',
       testID: '61676815' do

      result = list_support_portal_users(
        user:   requester_user,
        params: { group_id: 0 }
      )

      expect(response).to have_http_status(:ok)
      aggregate_failures do
        expect(result['users']).to eq([])
        expect(result['meta']['current_page']).to eq(1)
        expect(result['meta']['per_page']).to eq(100)
        expect(result['meta']['total_pages']).to eq(1)
        expect(result['meta']['total_entries']).to eq(0)
      end
    end

    # ── 61676816 ─────────────────────────────────────────────────────────────
    context 'pagination' do
      let(:req_pag_group) { make_group }
      let(:second_agent_data) do
        it_agent_role_id = Account.current.roles.find_by(name: 'IT Agent')&.id
        ws_id = Account.current.workspaces.find_by(primary: true)&.display_id || 1
        Sidekiq::Testing.fake! do
          create_agent(
            email:      "reqpag2_#{SecureRandom.hex(4)}@reqpag.freshservice.com",
            first_name: 'Req Pag Agent',
            roles:      [{ role_id: it_agent_role_id, assignment_scope: 'entire_helpdesk',
                           workspace_id: ws_id }],
            headers:    admin_api_headers
          )
        end
      end
      let(:second_agent) { User.find(second_agent_data['agent']['id']) }

      before do
        req_pag_group
        add_agent_as_group_member(user: admin_user, group: req_pag_group)
        second_agent
        add_agent_as_group_member(user: second_agent, group: req_pag_group)
        requester_user # ensure requester exists
      end

      it 'per_page limits the entries per page; meta reflects the value',
         testID: '61676816' do
        result = list_support_portal_users(
          user:   requester_user,
          params: { agents: true, group_id: req_pag_group.id, per_page: 1 }
        )

        expect(response).to have_http_status(:ok)
        aggregate_failures do
          expect(result['users'].size).to eq(1)
          expect(result['meta']['current_page']).to eq(1)
          expect(result['meta']['per_page']).to eq(1)
          expect(result['meta']['total_pages']).to eq(2)
          expect(result['meta']['total_entries']).to eq(2)
        end
      end

      it 'page param controls which agents are returned; page 2 yields a different agent',
         testID: '61676816' do
        result_p1 = list_support_portal_users(
          user:   requester_user,
          params: { agents: true, group_id: req_pag_group.id, page: 1, per_page: 1 }
        )
        expect(response).to have_http_status(:ok)
        expect(result_p1['meta']['current_page']).to eq(1)

        result_p2 = list_support_portal_users(
          user:   requester_user,
          params: { agents: true, group_id: req_pag_group.id, page: 2, per_page: 1 }
        )
        expect(response).to have_http_status(:ok)
        aggregate_failures do
          expect(result_p2['meta']['current_page']).to eq(2)
          expect(result_p2['meta']['per_page']).to eq(1)
          expect(result_p2['meta']['total_pages']).to eq(2)
          expect(result_p2['meta']['total_entries']).to eq(2)
          expect(result_p2['users'].first['id']).not_to eq(result_p1['users'].first['id'])
        end
      end
    end
  end

  # ──────────────────────────────────────────────────────────────────────────
  # context: non-logged-in user
  # ──────────────────────────────────────────────────────────────────────────

  context 'when not authenticated (non-logged-in user)' do
    it 'returns 401 with a login error message',
       testID: '61676818' do
      list_support_portal_users_as_guest(params: { agents: true })

      expect(response).to have_http_status(:unauthorized)
      result = parse_response_body
      expect(result['error']).to eq('You must be logged in to perform this action')
    end
  end
end
