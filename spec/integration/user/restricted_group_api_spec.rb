# frozen_string_literal: true

RSpec.describe 'API Restricted Group Access Control', type: :request do
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentGroupApiHelper
  include Integration::Core::TicketApiHelper

  before_all do
    @account = make_account_current

    Itil::ItTaskForm.where(account_id: @account.id, module_id: 5).delete_all
    @account.reload
    @account.build_ticket_task_form(
      name: 'Ticket Task Form',
      fields: FormService::ItTaskFields.get_default_fields
    ).save!

    Helpdesk::TimeSheetForm.where(account_id: @account.id, module_id: 4).delete_all
    @account.reload
    @account.build_time_sheet_form(
      name: 'Time Sheet Form',
      fields: FormService::TimeSheetFields.get_default_fields
    ).save!

    @account.reload
    Workspace.primary_workspace.make_current

    @admin_user = User.find_by(email: 'sample@freshservice.com')

    @group_agent = create(:user_agent, account: @account,
                          email: "agent_#{SecureRandom.hex(6)}@freshservice.com",
                          name: 'GroupAgent')

    group = build(:group, name: "group_#{SecureRandom.hex(4)}", business_function: 'it')
    group.account_id = @account.id
    group.restricted = true
    group.escalate_to = @group_agent.id
    group.workspace_id = Workspace.primary_workspace_display_id
    group.save(validate: false)
    group.agent_groups.create!(user_id: @group_agent.id, account_id: @account.id,
                               leader: true, observer: false)
    @restricted_group_id = group.id

    Workspace.current&.clear_workspace_groups_from_cache
    Account.current.clear_workspaces_from_cache
    Account.current.remove_instance_variable("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}") if Account.current.instance_variable_defined?("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}")

    requester = create(:user, account: @account,
                       email: "req_#{SecureRandom.hex(6)}@freshservice.com")

    # -- Ticket test data --
    @restricted_ticket = create(:ticket, account: @account,
                                subject: "ticket_#{SecureRandom.hex(4)}",
                                requester_id: requester.id,
                                status: 3, priority: 3,
                                group_id: @restricted_group_id)

    @restricted_sr = create(:ticket, account: @account,
                            subject: "sr_#{SecureRandom.hex(4)}",
                            ticket_type: 'Service Request',
                            requester_id: requester.id,
                            status: 3, priority: 3,
                            group_id: @restricted_group_id)

    # -- Task test data (ticket already in restricted group) --
    @task_ticket = create(:ticket, account: @account,
                          subject: "ticket_#{SecureRandom.hex(4)}",
                          requester_id: requester.id,
                          status: 3, priority: 3,
                          group_id: @restricted_group_id)

    now = Time.current
    next_task_did = (Itil::ItTask.where(account_id: @account.id).maximum(:display_id) || 0) + 1

    pre_task_title = "task_#{SecureRandom.hex(4)}"
    Itil::ItTask.insert({
      title: pre_task_title,
      display_id: next_task_did,
      group_id: @restricted_group_id,
      status: 1,
      notify_before: 0,
      account_id: @account.id,
      taskable_type: 'Helpdesk::Ticket',
      taskable_id: @task_ticket.id,
      workspace_id: Workspace.primary_workspace_display_id,
      created_at: now,
      updated_at: now
    })
    @pre_task = Itil::ItTask.find_by!(title: pre_task_title, account_id: @account.id)

    # -- Global ticket (for positive tests across tasks & time entries) --
    @global_ticket = create(:ticket, account: @account,
                            subject: "ticket_#{SecureRandom.hex(4)}",
                            requester_id: requester.id,
                            status: 3, priority: 3)

    global_task_title = "task_#{SecureRandom.hex(4)}"
    next_task_did += 1
    Itil::ItTask.insert({
      title: global_task_title,
      display_id: next_task_did,
      group_id: @restricted_group_id,
      status: 1,
      notify_before: 0,
      account_id: @account.id,
      taskable_type: 'Helpdesk::Ticket',
      taskable_id: @global_ticket.id,
      workspace_id: Workspace.primary_workspace_display_id,
      created_at: now,
      updated_at: now
    })
    @global_task = Itil::ItTask.find_by!(title: global_task_title, account_id: @account.id)

    # -- Time entry test data --
    @te_ticket = create(:ticket, account: @account,
                        subject: "ticket_#{SecureRandom.hex(4)}",
                        requester_id: requester.id,
                        status: 3, priority: 3,
                        group_id: @restricted_group_id)

    te_task_title = "task_#{SecureRandom.hex(4)}"
    next_task_did += 1
    Itil::ItTask.insert({
      title: te_task_title,
      display_id: next_task_did,
      group_id: @restricted_group_id,
      status: 1,
      notify_before: 0,
      account_id: @account.id,
      taskable_type: 'Helpdesk::Ticket',
      taskable_id: @te_ticket.id,
      workspace_id: Workspace.primary_workspace_display_id,
      created_at: now,
      updated_at: now
    })
    @te_task = Itil::ItTask.find_by!(title: te_task_title, account_id: @account.id)

    @te_with_task = Helpdesk::TimeSheet.create!(
      note: 'test_entry', time_spent: 10800, billable: true,
      user_id: @group_agent.id, workable: @te_ticket,
      account_id: @account.id, executed_at: Time.zone.now,
      start_time: Time.zone.now, it_task_id: @te_task.id
    )

    @te_without_task = Helpdesk::TimeSheet.create!(
      note: 'test_entry', time_spent: 10800, billable: true,
      user_id: @group_agent.id, workable: @te_ticket,
      account_id: @account.id, executed_at: Time.zone.now,
      start_time: Time.zone.now
    )

    # Global ticket time entries for positive tests
    @global_te_with_task = Helpdesk::TimeSheet.create!(
      note: 'test_entry', time_spent: 10800, billable: true,
      user_id: @group_agent.id, workable: @global_ticket,
      account_id: @account.id, executed_at: Time.zone.now,
      start_time: Time.zone.now, it_task_id: @global_task.id
    )

    @global_te_without_task = Helpdesk::TimeSheet.create!(
      note: 'test_entry', time_spent: 10800, billable: true,
      user_id: @group_agent.id, workable: @global_ticket,
      account_id: @account.id, executed_at: Time.zone.now,
      start_time: Time.zone.now
    )

    # -- Conversation test data --
    @note_ticket = create(:ticket, account: @account,
                          subject: "ticket_#{SecureRandom.hex(4)}",
                          requester_id: requester.id,
                          status: 3, priority: 3,
                          group_id: @restricted_group_id)

    @public_note = Helpdesk::Note.new(
      notable: @note_ticket, private: false, incoming: false,
      source: 2, user_id: @admin_user.id, account_id: @account.id
    )
    @public_note.build_note_body(body: 'test note', body_html: 'test note')
    @public_note.save(validate: false)

    @private_note = Helpdesk::Note.new(
      notable: @note_ticket, private: true, incoming: false,
      source: 2, user_id: @admin_user.id, account_id: @account.id
    )
    @private_note.build_note_body(body: 'test note', body_html: 'test note')
    @private_note.save(validate: false)
  end

  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(@admin_user)
    }
  end
  let(:read_headers) do
    {
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(@admin_user)
    }
  end

  before do
    @account.make_current

    @account.clear_account_features_cache
    @account.features.reload

    @account.enable_restricted_groups_in_secondary_workspaces!
    enable_feature(:secret_groups)
    enable_feature(:agent_assignability)

    @admin_user.clear_unaccessible_group_cache
  end

  after do
    make_account_current
    @account.clear_restricted_groups_in_secondary_workspaces!
    disable_feature(:secret_groups)
    disable_feature(:agent_assignability)
  end

  def expect_forbidden_response
    expect(response).to have_http_status(:forbidden),
      -> { "Expected 403 but got #{response.status}. Body: #{response.body}" }
    json = parse_response_body
    expect(json['code']).to eq('access_denied')
    expect(json['message']).to eq('You are not authorized to perform this action.')
  end

  # ============================================================
  # TICKETS
  # ============================================================
  describe 'tickets in restricted groups' do
    it 'returns 403 when non-member admin views ticket in restricted group',
       testID: '61658040' do
      get_ticket(ticket_id: @restricted_ticket.display_id, headers: read_headers)
      expect_forbidden_response
    end

    it 'returns 403 when non-member admin retrieves restricted group ticket',
       testID: '61658041' do
      get_ticket(ticket_id: @restricted_ticket.display_id, headers: read_headers)
      expect_forbidden_response
    end

    it 'returns 403 when non-member admin updates restricted group ticket',
       testID: '61658042' do
      update_ticket(ticket_id: @restricted_ticket.display_id, subject: 'Updated subject', headers: headers)
      expect_forbidden_response
    end

    it 'returns 403 when non-member admin deletes restricted group ticket',
       testID: '61658043' do
      delete_ticket(ticket_id: @restricted_ticket.display_id, headers: headers)
      expect_forbidden_response
    end

    it 'returns 403 when non-member admin restores restricted group ticket',
       testID: '61658044' do
      restore_ticket(ticket_id: @restricted_ticket.display_id, headers: headers)
      expect_forbidden_response
    end

    it 'returns 403 when non-member admin views requested items of restricted group service request',
       testID: '61658045' do
      list_ticket_requested_items(ticket_id: @restricted_sr.display_id, headers: read_headers)
      expect_forbidden_response
    end

    it 'returns 403 when non-member admin views CSAT response of restricted group ticket',
       testID: '61658046' do
      get_ticket_csat_response(ticket_id: @restricted_ticket.display_id, headers: read_headers)
      expect_forbidden_response
    end
  end

  # ============================================================
  # TASKS
  # ============================================================
  describe 'tasks on restricted group tickets' do
    it 'returns 403 when non-member admin creates task on restricted group ticket',
       testID: '61658047' do
      create_ticket_task(
        ticket_id: @task_ticket.display_id,
        body: { title: 'test task' },
        headers: headers
      )
      expect_forbidden_response
    end

    it 'returns 403 when non-member admin views task on restricted group ticket',
       testID: '61658048' do
      get_ticket_task(ticket_id: @task_ticket.display_id, task_id: @pre_task.display_id, headers: read_headers)
      expect_forbidden_response
    end

    it 'returns 403 when non-member admin lists tasks on restricted group ticket',
       testID: '61658049' do
      list_ticket_tasks(ticket_id: @task_ticket.display_id, headers: read_headers)
      expect_forbidden_response
    end

    it 'returns 403 when non-member admin updates task on restricted group ticket',
       testID: '61658050' do
      update_ticket_task(
        ticket_id: @task_ticket.display_id,
        task_id: @pre_task.display_id,
        body: { title: 'updated task' },
        headers: headers
      )
      expect_forbidden_response
    end

    it 'returns 403 when non-member admin deletes task on restricted group ticket',
       testID: '61658052' do
      delete_ticket_task(ticket_id: @task_ticket.display_id, task_id: @pre_task.display_id, headers: headers)
      expect_forbidden_response
    end

    it 'allows non-member admin to view task on global ticket even when task group is restricted',
       testID: '61658051' do
      get_ticket_task(ticket_id: @global_ticket.display_id, task_id: @global_task.display_id, headers: read_headers)

      expect(response).to have_http_status(:ok)
      json = parse_response_body
      expect(json.dig('task', 'title')).to eq(@global_task.title)
    end
  end

  # ============================================================
  # TIME ENTRIES
  # ============================================================
  describe 'time entries on restricted group tickets' do
    it 'returns 403 when non-member admin creates time entry on restricted group ticket',
       testID: '61658053' do
      create_ticket_time_entry(
        ticket_id: @te_ticket.display_id,
        body: { note: 'notes', timer_running: true, agent_id: @group_agent.id },
        headers: headers
      )
      expect_forbidden_response
    end

    it 'returns 403 when non-member admin views task-based time entry on restricted ticket',
       testID: '61658054' do
      get_ticket_time_entry(ticket_id: @te_ticket.display_id, time_entry_id: @te_with_task.id, headers: read_headers)
      expect_forbidden_response
    end

    it 'returns 403 when non-member admin views ticket-based time entry on restricted ticket',
       testID: '61658055' do
      get_ticket_time_entry(ticket_id: @te_ticket.display_id, time_entry_id: @te_without_task.id, headers: read_headers)
      expect_forbidden_response
    end

    it 'returns 403 when non-member admin lists all time entries on restricted ticket',
       testID: '61658056' do
      list_ticket_time_entries(ticket_id: @te_ticket.display_id, headers: read_headers)
      expect_forbidden_response
    end

    it 'returns 403 when non-member admin updates task-based time entry on restricted ticket',
       testID: '61658057' do
      update_ticket_time_entry(
        ticket_id: @te_ticket.display_id,
        time_entry_id: @te_with_task.id,
        body: { note: 'updated notes', timer_running: true },
        headers: headers
      )
      expect_forbidden_response
    end

    it 'returns 403 when non-member admin updates ticket-based time entry on restricted ticket',
       testID: '61658058' do
      update_ticket_time_entry(
        ticket_id: @te_ticket.display_id,
        time_entry_id: @te_without_task.id,
        body: { note: 'updated notes', timer_running: true },
        headers: headers
      )
      expect_forbidden_response
    end

    it 'returns 403 when non-member admin deletes task-based time entry on restricted ticket',
       testID: '61658059' do
      delete_ticket_time_entry(ticket_id: @te_ticket.display_id, time_entry_id: @te_with_task.id, headers: headers)
      expect_forbidden_response
    end

    it 'returns 403 when non-member admin deletes ticket-based time entry on restricted ticket',
       testID: '61658060' do
      delete_ticket_time_entry(ticket_id: @te_ticket.display_id, time_entry_id: @te_without_task.id, headers: headers)
      expect_forbidden_response
    end

    it 'allows non-member admin to view task-based time entry on non-restricted ticket',
       testID: '61658061' do
      get_ticket_time_entry(ticket_id: @global_ticket.display_id, time_entry_id: @global_te_with_task.id, headers: read_headers)

      expect(response).to have_http_status(:ok)
      json = parse_response_body
      expect(json.dig('time_entry', 'id')).to eq(@global_te_with_task.id)
    end

    it 'allows non-member admin to view ticket-based time entry on non-restricted ticket',
       testID: '61658062' do
      get_ticket_time_entry(ticket_id: @global_ticket.display_id, time_entry_id: @global_te_without_task.id, headers: read_headers)

      expect(response).to have_http_status(:ok)
      json = parse_response_body
      expect(json.dig('time_entry', 'id')).to eq(@global_te_without_task.id)
    end
  end

  # ============================================================
  # CONVERSATIONS
  # ============================================================
  describe 'conversations on restricted group tickets' do
    it 'returns 403 when non-member admin replies to restricted group ticket',
       testID: '61658063' do
      create_ticket_reply(
        ticket_id: @note_ticket.display_id,
        body: { body: 'reply text' },
        headers: headers
      )
      expect_forbidden_response
    end

    it 'returns 403 when non-member admin adds note to restricted group ticket',
       testID: '61658064' do
      create_ticket_note(
        ticket_id: @note_ticket.display_id,
        body: { body: 'note text' },
        headers: headers
      )
      expect_forbidden_response
    end

    it 'returns 403 when non-member admin adds public note to restricted group ticket',
       testID: '61658065' do
      create_ticket_note(
        ticket_id: @note_ticket.display_id,
        body: { body: 'public note', private: false },
        headers: headers
      )
      expect_forbidden_response
    end

    it 'returns 403 when non-member admin updates public conversation on restricted ticket',
       testID: '61658066' do
      update_conversation(conversation_id: @public_note.id, body: { body: 'updated note' }, headers: headers)
      expect_forbidden_response
    end

    it 'returns 403 when non-member admin updates private conversation on restricted ticket',
       testID: '61658067' do
      update_conversation(conversation_id: @private_note.id, body: { body: 'updated note' }, headers: headers)
      expect_forbidden_response
    end

    it 'returns 403 when non-member admin deletes public conversation on restricted ticket',
       testID: '61658068' do
      delete_conversation(conversation_id: @public_note.id, headers: headers)
      expect_forbidden_response
    end

    it 'returns 403 when non-member admin deletes private conversation on restricted ticket',
       testID: '61658069' do
      delete_conversation(conversation_id: @private_note.id, headers: headers)
      expect_forbidden_response
    end

    it 'returns 403 when non-member admin views all conversations on restricted ticket',
       testID: '61658070' do
      list_ticket_conversations(ticket_id: @note_ticket.display_id, headers: read_headers)
      expect_forbidden_response
    end
  end
end
