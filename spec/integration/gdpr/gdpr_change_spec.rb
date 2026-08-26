# frozen_string_literal: true

# Converted from freshservice_automation/spec/ESM/gdpr/esm_change_spec.rb
#
# Source testIDs: 61639554, 61639555, 61639556, 61639557, 61639558, 61639559,
#                 61639560, 61639561, 61639562, 61639563
#
# Skipped (UI-only assertions — require browser-level DOM inspection):
#   61639555 — Asset "Used By" shows "Forgotten User" for forgotten agent (asset tab UI)
#   61639558 — Note conversation displays "Forgotten User" for forgotten agent (notes tab UI)
#   61639559 — Note author name renders as "Forgotten User" (notes tab UI)
#   61639561 — Asset "Used By" shows "Forgotten User" for forgotten requester (asset tab UI)
#   61639563 — CAB approval note shows "Forgotten User" (approval tab UI; CAB request itself is UI-only)
#
# Scope: ITSM account/workspace setup only. MSP-specific GDPR flows are intentionally out of scope
# for this ticket (FS-372329).

RSpec.describe 'GDPR - Change Module: Forget User', type: :request do
  include Integration::Core::ChangesApiHelper
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentRoleApiHelper
  include Integration::UserManagement::AgentGroupApiHelper
  include Integration::UserManagement::RequesterApiHelper

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) { {} }
  let(:cookie_headers) { headers.merge('HTTP_COOKIE' => generate_cookie(admin_user)) }
  let(:v2_headers) { headers.merge('Authorization' => generate_authorization_header(admin_user)) }

  before do
    allow_any_instance_of(Account).to receive(:agents_details_from_cache) { |acct|
      ::User.where(account_id: acct.id).users.technicians.select('id, name, string_uc02, email').to_a
    }
    # user_portal_mappings table is not yet migrated in the test database
    allow_any_instance_of(User).to receive(:user_portal_mapping).and_return(nil)
  end

  def find_it_agent_role_id
    roles = list_agent_roles(headers: cookie_headers).fetch('roles', [])
    raise ArgumentError, 'No agent roles returned from list_agent_roles' if roles.empty?

    roles.find { |r| r['name'] == 'IT Agent' }&.fetch('id') || roles.first.fetch('id')
  end

  def gdpr_change_attributes
    {
      status: 1, priority: 2, change_type: 2, impact: 1, risk: 2,
      planned_start_date: Time.current.utc.iso8601,
      planned_end_date: (Time.current + 6.hours).utc.iso8601
    }
  end

  def create_agent_and_group_for_forget
    role_id = find_it_agent_role_id
    agent = create_agent!(
      headers: cookie_headers,
      roles: [{ role_id: role_id, assignment_scope: 'entire_helpdesk' }]
    )
    agent_id = agent['user_id'] || agent['id']
    group = create_agent_group!(
      headers: cookie_headers,
      members: [agent_id, admin_user.id]
    )
    [agent_id, group['id']]
  end

  def create_change_with_forget_tasks(agent_id:, group_id:)
    change = create_change!(
      headers: v2_headers,
      requester_id: admin_user.id,
      agent_id: agent_id,
      group_id: group_id,
      **gdpr_change_attributes
    )
    change_id = change['id']
    agent_task_id = create_change_task(
      change_id: change_id,
      body: agent_task_body(agent_id),
      headers: v2_headers
    )['task']['id']
    group_task_id = create_change_task(
      change_id: change_id,
      body: group_task_body(group_id),
      headers: v2_headers
    )['task']['id']
    [change_id, agent_task_id, group_task_id]
  end

  def agent_task_body(agent_id)
    {
      title: "Agent task #{SecureRandom.hex(4)}",
      description: 'Task assigned to agent',
      due_date: (Time.current + 1.day).iso8601,
      status: 1, notify_before: 0,
      agent_id: agent_id
    }
  end

  def group_task_body(group_id)
    {
      title: "Group task #{SecureRandom.hex(4)}",
      description: 'Task assigned to group only',
      due_date: (Time.current + 1.day).iso8601,
      status: 1, notify_before: 0,
      group_id: group_id
    }
  end

  def forget_agent_and_nullify_dependents(agent_id)
    forget_agent(user_id: agent_id, headers: cookie_headers)
    expect(response).to have_http_status(:no_content),
      -> { "Forget agent (user_id=#{agent_id}) failed: HTTP #{response.status} (#{response.code}): #{response.body}" }
    # NullifyAgentDependents is enqueued from Agent#after_commit(:destroy). We do not
    # wrap forget_agent in Sidekiq::Testing.inline!: that runs every enqueued job
    # synchronously (e.g. Workers::AddRequesterToGroups, SearchV2::SearchPoller) without
    # the server middleware account context, which surfaces as 500 on the HTTP request.
    # Integration tests otherwise queue Sidekiq jobs without draining them, so call the
    # worker explicitly after a successful forget to mirror production nullification.
    @account.make_current
    NullifyAgentDependents.new.perform(user_id: agent_id)
  end

  # Shared setup: create agent, group, change with tasks, then forget agent.
  # NullifyAgentDependents clears owner_id on itil_changes / itil_tasks in the DB; the
  # change API exposes that column as +agent_id+ (see ChangeBlueprint owner_id → agent_id).
  def setup_agent_forget_scenario
    agent_id, group_id = create_agent_and_group_for_forget
    change_id, agent_task_id, group_task_id = create_change_with_forget_tasks(
      agent_id: agent_id, group_id: group_id
    )
    forget_agent_and_nullify_dependents(agent_id)
    {
      agent_id: agent_id, group_id: group_id, change_id: change_id,
      agent_task_id: agent_task_id, group_task_id: group_task_id
    }
  end

  def create_gdpr_requester_for_forget
    requester_email = "gdpr_req_#{SecureRandom.hex(6)}@example.com"
    requester = create_requester_v2!(
      headers: v2_headers,
      first_name: "GDPRReq#{SecureRandom.hex(4)}",
      primary_email: requester_email
    )
    [requester['id'], requester_email]
  end

  def create_change_for_requester_forget(requester_id)
    create_change!(
      headers: v2_headers,
      requester_id: requester_id,
      **gdpr_change_attributes
    )['id']
  end

  def add_optional_change_note(change_id:, requester_email:)
    create_change_note(
      change_id: change_id,
      body: { body: "Note #{SecureRandom.hex(4)}", notify_emails: [requester_email] },
      headers: v2_headers
    )
    expect(response).to have_http_status(:created)
  end

  def forget_requester_via_api(requester_id)
    Sidekiq::Testing.inline! do
      delete "/api/v2/requesters/#{requester_id}/forget", headers: v2_headers
      expect(response).to have_http_status(:no_content)
    end
  end

  # Shared setup: create requester, change, then forget requester.
  def setup_requester_forget_scenario(with_note: false)
    requester_id, requester_email = create_gdpr_requester_for_forget
    change_id = create_change_for_requester_forget(requester_id)
    add_optional_change_note(change_id: change_id, requester_email: requester_email) if with_note
    forget_requester_via_api(requester_id)
    { requester_id: requester_id, requester_email: requester_email, change_id: change_id }
  end

  describe 'agent forget effects on change' do
    # Classification: High Importance
    # Type: Functional
    # Scenario: GDPR forget nullifies assigned agent on the change (API field agent_id)
    # Impact: GDPR compliance — owner assignment removed from change after anonymization
    it 'nullifies agent_id on the change', testID: '61639554' do
      ctx = setup_agent_forget_scenario

      change_data = get_change(change_id: ctx[:change_id], headers: v2_headers)
      # DB column is owner_id; JSON uses agent_id per ChangeBlueprint.
      expect(change_data['change']['agent_id']).to be_nil
    end

    # Classification: High Importance
    # Type: Functional
    # Scenario: GDPR forget nullifies assigned agent on a task (API field agent_id)
    # Impact: GDPR compliance — owner removed from task assignments after anonymization
    it 'nullifies agent_id on the agent-assigned task', testID: '61639556' do
      ctx = setup_agent_forget_scenario

      task_data = get_change_task(
        change_id: ctx[:change_id], task_id: ctx[:agent_task_id], headers: v2_headers
      )
      # DB column is owner_id; JSON uses agent_id per ItTaskBlueprint.
      expect(task_data['task']['agent_id']).to be_nil
    end

    # Classification: High Importance
    # Type: Functional
    # Scenario: Group task retains group_id even when its group member agent is forgotten
    # Impact: GDPR compliance — group assignment preserved; only personal agent link is removed
    it 'retains group_id on the group-assigned task', testID: '61639557' do
      ctx = setup_agent_forget_scenario

      task_data = get_change_task(
        change_id: ctx[:change_id], task_id: ctx[:group_task_id], headers: v2_headers
      )
      expect(task_data['task']['group_id']).not_to be_nil
    end
  end

  describe 'requester forget effects on change' do
    # Classification: High Importance
    # Type: Functional
    # Scenario: Requester is no longer accessible via the API after GDPR forget
    # Impact: GDPR compliance — requester PII erased; identity removed from active user scope
    it 'removes the forgotten requester from the active requester API', testID: '61639560' do
      ctx = setup_requester_forget_scenario

      # Request-spec assertion (no User.find): forgotten contacts are excluded from the
      # active requester scope, so GET /api/v2/requesters/:id returns 404.
      view_requester_v2(id: ctx[:requester_id], headers: v2_headers)
      expect(response).to have_http_status(:not_found),
        "Forgotten requester (id=#{ctx[:requester_id]}) should not be accessible via the API"

      # The change retains the requester_id for audit-trail purposes — only PII
      # fields (name, email, etc.) are erased, not the record link itself.
      change_data = get_change(change_id: ctx[:change_id], headers: v2_headers)
      expect(change_data['change']['requester_id']).to eq(ctx[:requester_id])
    end

    # Classification: High Importance
    # Type: Functional
    # Scenario: Note notify_emails preserve the original email after the requester is forgotten
    # Impact: GDPR compliance — audit trail of notifications retained for accountability
    it 'retains notify_emails on change notes after requester forget', testID: '61639562' do
      ctx = setup_requester_forget_scenario(with_note: true)

      notes_data = list_change_notes(change_id: ctx[:change_id], headers: v2_headers)
      notified_note = notes_data['notes']&.find { |n| n['notify_emails']&.include?(ctx[:requester_email]) }
      expect(notified_note).not_to be_nil,
        "Expected a note with notify_emails containing #{ctx[:requester_email]}"
    end
  end
end
