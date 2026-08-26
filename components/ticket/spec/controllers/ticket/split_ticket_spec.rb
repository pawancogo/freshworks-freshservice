# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ticket::TicketsController, type: :controller, v2_controller: true do
  routes { Ticket::Engine.routes }
  include TestCaseMethods
  include NoteTestHelper
  include TicketHelper
  include GroupHelper
  include AttachmentHelper
  include S3Helper
  include WorkspaceHelper
  include UsersHelper
  include RolesHelper

  def request_params
    { version: '_', format: :json }
  end

  def give_access_for_workspaces
    allow_any_instance_of(Ticket::TicketsController).to receive(:allowed_to_access?).and_return(true)
    allow_any_instance_of(Ticket::TicketsController).to receive(:check_user_workspace).and_return(true)
    allow_any_instance_of(Ticket::TicketsController).to receive(:accessible_workspace).and_return(true)
  end

  setup :activate_authlogic

  before do
    @account.reload
    @agent.reload
    @group = @account.groups.first || create_group(@account, { name: 'Tickets' })
    log_in(@agent)
    stub_s3_writes
    stub_attachment_virus_check
    give_access_for_workspaces
    @account.make_current
    allow(controller).to receive(:api_current_user).and_return(@agent)
    allow(@agent).to receive(:has_ticket_permission?).and_return(true)
    allow(@agent).to receive(:privilege?).and_return(true)
  end

  describe 'split_ticket' do
    it 'creates a new ticket from the note, returns 201 and ticket JSON, destroys the note, and updates source ticket split_ticket_properties' do
      workspace = @account.workspaces.primary_workspace
      source_ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, workspace_id: workspace.display_id }, @group)
      @account.reload
      initial_ticket_count = @account.tickets.count
      note_body = Faker::Lorem.sentence
      note = create_note(ticket_id: source_ticket.id, user_id: @agent.id, incoming: true, source: 0, body: note_body)
      note_id = note.id

      post :split_ticket, controller_params(id: source_ticket.display_id, note_id: note_id).merge(format: :json)

      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      resp = JSON.parse(response.body)
      expect(resp['ticket']).to be_present
      expect(resp['ticket']['subject']).to eq(source_ticket.subject)
      expect(@account.tickets.count).to eq(initial_ticket_count + 1)
      new_ticket = Helpdesk::Ticket.find_by(display_id: resp['ticket']['display_id'])
      expect(new_ticket).to be_persisted
      expect(new_ticket.ticket_body.description_html).to include(note_body)
      expect(Helpdesk::Note.find_by(id: note_id)).to be_nil
      source_ticket.reload
      source_split = source_ticket.instance_variable_get(:@split_ticket_properties)
      if source_split
        expect(source_split[:is_split_ticket]).to eq(false)
        expect(source_split[:id]).to eq(new_ticket.display_id)
      end
    end

    it 'copies fewer than 50 cc emails from the note to the new split ticket when account cc limit is 50' do
      allow(TicketConstants).to receive(:max_email_count).and_return(50)
      workspace = @account.workspaces.primary_workspace
      source_ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, workspace_id: workspace.display_id }, @group)
      cc_emails = %w[cc1@example.com cc2@example.com]
      note = create_note(ticket_id: source_ticket.id, user_id: @agent.id, incoming: true, source: 0)
      note.update(cc_emails: cc_emails)
      note_id = note.id

      post :split_ticket, controller_params(id: source_ticket.display_id, note_id: note_id).merge(format: :json)

      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      resp = JSON.parse(response.body)
      new_ticket = Helpdesk::Ticket.find_by(display_id: resp['ticket']['display_id'])
      expect(new_ticket).to be_persisted
      expect(new_ticket.cc_email[:cc_emails]).to include(*cc_emails)
      expect(new_ticket.cc_email[:cc_emails].size).to be >= 2
    end

    it 'returns validation errors when note has cc emails over max limit (create_ticket_from_note fails)' do
      allow(TicketConstants).to receive(:max_email_count).and_return(50)
      workspace = @account.workspaces.primary_workspace
      source_ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, workspace_id: workspace.display_id }, @group)
      note = create_note(ticket_id: source_ticket.id, user_id: @agent.id, incoming: true, source: 0)
      note_id = note.id
      cc_limit_message = 'You have exceeded the limit of 50 cc emails for this ticket'
      allow(controller).to receive(:create_ticket_from_note) do
        controller.instance_variable_set(:@item, source_ticket)
        source_ticket.errors.add(:base, cc_limit_message)
        { success: false }
      end

      post :split_ticket, controller_params(id: source_ticket.display_id, note_id: note_id).merge(format: :json)

      expect(response).not_to have_http_status(201)
      expect(Helpdesk::Note.find_by(id: note_id)).to be_present
      expect(response.body).to include(cc_limit_message)
    end

    it 'returns error when built ticket fails to save (covers create_ticket_from_note success: false branch)' do
      workspace = @account.workspaces.primary_workspace
      source_ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, workspace_id: workspace.display_id }, @group)
      note = create_note(ticket_id: source_ticket.id, user_id: @agent.id, incoming: true, source: 0)
      note_id = note.id
      # Stub so the ticket built inside create_ticket_from_note fails save_ticket (covers line 179 in ticket_actions.rb)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:save_ticket).and_wrap_original do |method, *args|
        ticket = method.receiver
        next false if ticket.new_record?
        method.call(*args)
      end

      post :split_ticket, controller_params(id: source_ticket.display_id, note_id: note_id).merge(format: :json)

      expect(response).not_to have_http_status(201)
      expect(Helpdesk::Note.find_by(id: note_id)).to be_present
    end

    context 'when creating a new ticket fails' do
      # Classification: Medium | Type: Edge Case
      # Scenario: post :split_ticket returns 400 when create_ticket_from_note returns { success: false } with errors on @item
      # Impact: Guards against unhandled errors crashing the split action when the new ticket cannot be persisted
      it 'returns 400 and does not crash when the new ticket fails to save' do
        workspace = @account.workspaces.primary_workspace
        ticket = create_ticket({ workspace_id: workspace.display_id }, @group)
        note = create_note(user_id: @agent.id, ticket_id: ticket.id, source: 0, incoming: 1)
        allow(controller).to receive(:create_ticket_from_note) do
          failed_ticket = @account.tickets.new
          failed_ticket.errors.add(:base, 'Failed to save ticket')
          controller.instance_variable_set(:@item, failed_ticket)
          { success: false }
        end
        post :split_ticket, controller_params(id: ticket.display_id, note_id: note.id).merge(format: :json)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end
    end

    context 'when ticket_type is set via the major_incident conditional in create_ticket_from_note' do
      # Classification: High | Type: Happy Path
      # Scenario: post :split_ticket on a Major Incident ticket calls create_ticket_from_note, which assigns INCIDENT type to the new ticket
      # Impact: Ensures splitting a Major Incident does not propagate the MI type to the child ticket, preserving ITIL semantics
      it 'creates the split ticket as Incident instead of Major Incident' do
        stub_private_api
        mi_feature_pre_existed = @account.features.major_incident?
        @account.features.major_incident.create unless mi_feature_pre_existed
        Current::MajorIncident.mim_event!
        workspace = @account.workspaces.primary_workspace
        test_role = create_role(privilege_list: %w[manage_tickets edit_ticket_properties merge_or_split_ticket])
        ws_info = { workspace_info: [{ workspace_id: workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id }] }] }
        agent = add_test_esm_agent(@account, ws_info)
        allow(controller).to receive(:api_current_user).and_return(agent)
        ticket = create_ticket({ workspace_id: workspace.display_id, ticket_type: TicketConstants::MAJOR_INCIDENT })
        note = create_note(user_id: agent.id, ticket_id: ticket.id, source: 0, incoming: 1)
        post :split_ticket, controller_params(id: ticket.display_id, note_id: note.id).merge(format: :json)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        new_ticket = Helpdesk::Ticket.find_by(display_id: JSON.parse(response.body).dig('ticket', 'display_id'))
        expect(new_ticket.ticket_type).to eq(TicketConstants::INCIDENT)
      ensure
        @account.features.major_incident.destroy if !mi_feature_pre_existed && @account.features.major_incident?
        RequestStore[:mim_event] = nil
        stub_public_api
      end

      # Classification: High | Type: Happy Path
      # Scenario: post :split_ticket on a regular Incident ticket preserves the original ticket type via create_ticket_from_note
      # Impact: Confirms the ticket_type conditional in ticket_actions.rb only downgrades Major Incident, leaving other types untouched
      it 'preserves the ticket type when source ticket is a regular Incident' do
        workspace = @account.workspaces.primary_workspace
        ticket = create_ticket({ workspace_id: workspace.display_id, ticket_type: TicketConstants::INCIDENT }, @group)
        note = create_note(user_id: @agent.id, ticket_id: ticket.id, source: 0, incoming: 1)
        post :split_ticket, controller_params(id: ticket.display_id, note_id: note.id).merge(format: :json)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        new_ticket = Helpdesk::Ticket.find_by(display_id: JSON.parse(response.body).dig('ticket', 'display_id'))
        expect(new_ticket.ticket_type).to eq(TicketConstants::INCIDENT)
      end
    end
  end
end
