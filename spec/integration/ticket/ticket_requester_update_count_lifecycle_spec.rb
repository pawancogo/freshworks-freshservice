# frozen_string_literal: true

# Metric: DB column requester_update_count — workflows, agent API, replies, lifecycle, merge.
# End-to-end via portal/API where the count should not increment, or merge behavior.
# Companion: ticket_requester_update_count_spec.rb (portal field updates that increment).

require_relative '../../integration_spec_helper'

RSpec.describe 'Ticket requester_update_count — lifecycle and no-increment', type: :request do
  include_context 'ticket requester update count'

  # ── No-increment scenarios (TC-61811572, TC-61811574) ──────────────────────

  it 'does not increment when workflow automation updates ticket on create (TC-61811572)', testID: 'TC-61811572' do
    make_account_current
    Workspace.primary_workspace&.make_current

    workflow = create_consolidated_workflow(
      name: "RUC auto-resolve on priority #{SecureRandom.hex(3)}",
      description: 'If priority is low, set status to resolved',
      status: Workflow::STATES[:active],
      position: 1,
      module_id: Workflow::WF_MODULES_LIST['ticket'],
      workspace_id: primary_ws_id,
      additional_config: { 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
      events: [{
        wf_node: 1,
        data: {
          performer: { type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s },
          events: [{ name: 'ticket_action', value: 'create' }]
        },
        flow: { 1 => 20001, 20001 => { 1 => 40001 } },
        label: 'On ticket create',
        nodes: [
          filter_hash(20001, :any, 'ticket', 'priority', 'is',
                      TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
                      'When priority is low'),
          action_hash(40001, 'ticket', 'Set status resolved', 'status',
                      ::Ticket::TicketField::TicketStatus::RESOLVED)
        ]
      }]
    )
    expect(workflow).to be_present
    expect(workflow.status).to eq(Workflow::STATES[:active])

    _, display_id = create_ticket_via_api!(req_user: requester, priority: 1)
    ticket = Helpdesk::Ticket.find_by(display_id: display_id)
    expect(ticket.priority).to eq(1)

    make_account_current
    ActsAsTenant.current_tenant = Account.current
    Sidekiq::Testing.inline! do
      enqueue_workflow({ 'ticket_action' => 'create' }, ticket.id, requester.id, 'Helpdesk::Ticket')
    end

    expect(ticket.reload.status).to eq(::Ticket::TicketField::TicketStatus::RESOLVED)
    expect(reload_count(display_id)).to eq(0)
  ensure
    workflow&.destroy rescue nil
  end

  it 'does not increment on agent API field update (TC-61811574)', testID: 'TC-61811574' do
    req = requester
    _, display_id = create_ticket_via_api!(req_user: req, priority: 2)
    expect(reload_count(display_id)).to eq(0)

    with_account_inline_sidekiq do
      update_ticket(ticket_id: display_id, headers: agent_auth_headers, priority: 3)
    end
    expect(response).to have_http_status(:ok)
    expect(reload_count(display_id)).to eq(0)
  end

  # ── Reply behaviour — no increment (TC-61816230, TC-61820937) ────────────
  # Replies/notes are not ticket field updates, so requester_update_count should stay unchanged.

  it 'does not increment when requester adds public reply on support portal (TC-61816230)', testID: 'TC-61816230' do
    req = requester
    _, display_id = create_ticket_via_api!(req_user: req)
    expect(reload_count(display_id)).to eq(0)

    sign_in_portal_user!(user: req, password: portal_password)

    with_account_inline_sidekiq do
      post "/support/v2/tickets/#{display_id}/notes",
           params: {
             helpdesk_note: {
               note_body_attributes: { body_html: '<p>Public reply from requester</p>' }
             }
           }.to_json,
           headers: json_headers
    end
    expect(response).to have_http_status(:created)
    expect(reload_count(display_id)).to eq(0)
  end

  it 'does not increment when requester-agent adds public reply via agent API (TC-61820937)', testID: 'TC-61820937' do
    dual_role_user = agent
    account.make_current
    dual_role_user.make_current

    _, display_id = create_ticket_via_api!(req_user: dual_role_user)
    expect(reload_count(display_id)).to eq(0)

    with_account_inline_sidekiq do
      create_ticket_note(
        ticket_id: display_id,
        body: { body: 'Reply from agent channel', private: false },
        headers: json_headers.merge('Authorization' => generate_authorization_header(dual_role_user))
      )
    end
    expect(response).to have_http_status(:created)
    expect(reload_count(display_id)).to eq(0)
  end

  # ── Lifecycle (TC-61811578, TC-61811580) ────────────────────────────────────

  it 'persists count across resolve and reopen via portal (TC-61811578)', testID: 'TC-61811578' do
    req = requester
    enable_fields_in_portal!(:status)
    _, display_id = create_ticket_via_api!(req_user: req, status: 2)
    sign_in_portal_user!(user: req, password: portal_password)

    portal_update_ticket!(display_id, { status: ::Ticket::TicketField::TicketStatus::RESOLVED })
    expect(reload_count(display_id)).to eq(1)

    sign_in_portal_user!(user: req, password: portal_password)
    portal_update_ticket!(display_id, { status: ::Ticket::TicketField::TicketStatus::OPEN })
    expect(reload_count(display_id)).to eq(2)
  end

  it 'remains zero when only agent acts via API (TC-61811580)', testID: 'TC-61811580' do
    req = requester
    _, display_id = create_ticket_via_api!(req_user: req)
    expect(reload_count(display_id)).to eq(0)

    with_account_inline_sidekiq do
      create_ticket_note(
        ticket_id: display_id,
        body: { body: 'Agent note only', private: true },
        headers: agent_auth_headers
      )
      expect(response).to have_http_status(:created)

      update_ticket(ticket_id: display_id, headers: agent_auth_headers, priority: 4)
      expect(response).to have_http_status(:ok)
    end
    expect(reload_count(display_id)).to eq(0)
  end

  # ── Merge (TC-61811592) ────────────────────────────────────────────────────

  it 'target ticket retains its own count after merge (TC-61811592)', testID: 'TC-61811592' do
    _, id_a = create_ticket_via_api!(req_user: requester, subject: "Merge RUC A #{SecureRandom.hex(3)}")
    _, id_b = create_ticket_via_api!(req_user: requester, subject: "Merge RUC B #{SecureRandom.hex(3)}")

    seed_requester_update_count!(Helpdesk::Ticket.find_by(display_id: id_a), 5)
    seed_requester_update_count!(Helpdesk::Ticket.find_by(display_id: id_b), 3)

    with_account_inline_sidekiq do
      post '/api/v2/merge-tickets',
           params: { source: { ticket_ids: [id_a] }, target: { ticket_id: id_b } }.to_json,
           headers: json_headers.merge('Authorization' => generate_authorization_header(agent))
    end
    expect(response).to have_http_status(:success)
    expect(Helpdesk::Ticket.find_by(display_id: id_b).reload.requester_update_count.to_i).to eq(3)
  end
end
