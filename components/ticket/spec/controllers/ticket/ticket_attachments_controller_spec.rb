require_relative '../../spec_helper'
require Rails.root.join('spec/support/ticket_helper.rb')

module Ticket
  RSpec.describe TicketAttachmentsController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include(::Ticket::TicketsTestHelper)
    include WorkspacesHelper
    include RolesHelper
    include GroupHelper
    include TicketHelper
    include UsersHelper
    include NoteHelper

    before(:each) do
      setup
    end

    def setup
      super
      @global_ws = global_workspace
      @primary_ws = primary_workspace
      @primary_ws.make_current
    end

    def wrap_cname(params)
      params
    end

    context 'Cases for delete conversation attachments with esm' do
      it 'should not delete conversation attachments when ticket is archived' do
        ticket = create_ticket({ status: 2 })
        note = FactoryBot.build(:helpdesk_note, account_id: @account.id, user_id: @agent.id, notable_type: 'Helpdesk::Ticket', notable_id: ticket.id)
        note.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                                description: Faker::Lorem.characters(number: 10),
                                account_id: @account.id)
        note.save
        attachment_id = note.attachments.first.id
        allow_any_instance_of(Helpdesk::Ticket).to(receive(:archive_ticket?).and_return(true))
        delete :destroy, construct_params(id: attachment_id, conversation_id: note.id)
        expect(response.status).to eq(403)
      ensure
        ticket&.destroy
        note&.destroy
      end

      it 'should delete conversation attachments esm' do
        allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
        allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
        allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(Account.current.priority_matrix_values_from_cache)
        Helpdesk::TicketField.where(account_id: @account.id).each do |field|
          mapping = Helpdesk::TicketFieldWsMapping.find_by(position: field.position, field_id: field.id, workspace_id: @primary_ws.display_id)
          Helpdesk::TicketFieldWsMapping.create(position: field.position, field_id: field.id, workspace_id: @primary_ws.display_id) unless mapping
        end
        ticket_fields = @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true )
        role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_tickets edit_note])
        ws_info = {
          workspace_info: [
            { workspace_id: @primary_ws.display_id, observer_of: [], roles: [{ role_id: role.id }] }
          ]
        }
        agent = add_test_esm_agent(@account, ws_info)
        log_in(agent)
        allow_any_instance_of(Ticket::TicketAttachmentsController).to receive(:current_user).and_return(agent)
        test_ticket = create_ticket({ status: 2, workspace_id: @primary_ws.display_id })
        body = Faker::Lorem.paragraph
        note = create_note({ source: test_ticket.source, ticket_id: test_ticket.id, body: body, user_id: @agent.id })
        note.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary), description: Faker::Lorem.characters(number: 10))
        note.save
        attachment_id = note.attachments.first.id
        delete :destroy, construct_params(id: attachment_id, conversation_id: note.id)
        expect(response.status).to eq(204)
        expect(note.reload.attachments.count == 0).to be_truthy
      ensure
        ticket_fields&.destroy
        role&.destroy
        test_ticket&.destroy
        note&.destroy
      end

      it 'should not delete conversation attachments non-esm' do
        role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_tickets])
        group_role_arr = [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }]
        new_agent = add_agent(@account, { user_roles_attributes: group_role_arr })
        log_in(new_agent)
        allow_any_instance_of(Ticket::TicketAttachmentsController).to receive(:current_user).and_return(new_agent)
        ticket = create_ticket({ status: 2 })
        note = FactoryBot.build(:helpdesk_note, account_id: @account.id, user_id: @agent.id, notable_type: 'Helpdesk::Ticket', notable_id: ticket.id)
        note.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                                description: Faker::Lorem.characters(number: 10),
                                account_id: @account.id)
        note.save
        attachment_id = note.attachments.first.id
        delete :destroy, construct_params(id: attachment_id, conversation_id: note.id)
        expect(response.status).to eq(403)
        expect(note.reload.attachments.count == 1).to be_truthy
      ensure
        ticket&.destroy
        note&.destroy
      end

      it 'should not delete conversation attachments esm' do
        allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
        allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
        allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(Account.current.priority_matrix_values_from_cache)
        Helpdesk::TicketField.where(account_id: @account.id).each do |field|
          mapping = Helpdesk::TicketFieldWsMapping.find_by(position: field.position, field_id: field.id, workspace_id: @primary_ws.display_id)
          Helpdesk::TicketFieldWsMapping.create(position: field.position, field_id: field.id, workspace_id: @primary_ws.display_id) unless mapping
        end
        ticket_fields = @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true )
        role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_tickets])
        ws_info = {
          workspace_info: [
            { workspace_id: @primary_ws.display_id, observer_of: [], roles: [{ role_id: role.id }] }
          ]
        }
        agent = add_test_esm_agent(@account, ws_info)
        log_in(agent)
        allow_any_instance_of(Ticket::TicketAttachmentsController).to receive(:current_user).and_return(agent)
        test_ticket = create_ticket({ status: 2, workspace_id: @primary_ws.display_id })
        body = Faker::Lorem.paragraph
        note = create_note({ source: test_ticket.source, ticket_id: test_ticket.id, body: body, user_id: @agent.id })
        note.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary), description: Faker::Lorem.characters(number: 10))
        note.save
        attachment_id = note.attachments.first.id
        delete :destroy, construct_params(id: attachment_id, conversation_id: note.id)
        expect(response.status).to eq(403)
        expect(note.reload.attachments.count == 1).to be_truthy
      ensure
        ticket_fields&.destroy
        role&.destroy
        test_ticket&.destroy
        note&.destroy
      end
    end

    it('check tkt attachment destroy') do
      allow_any_instance_of(DataTypeValidator).to(receive(:valid_type?).and_return(true))
      @request.env["CONTENT_TYPE"] = "multipart/form-data"
      ticket = create_ticket({}, @create_group)
      ticket.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary), description: Faker::Lorem.characters(number: 10))
      ticket.save
      attachment_id = ticket.attachments.first.id
      expect((ticket.reload.attachments.count == 1)).to(be_truthy)
      delete(:destroy, construct_params(id: attachment_id, ticket_id: ticket.display_id))
      expect((ticket.reload.attachments.count == 0)).to(be_truthy)
    end

    it('check tkt attachment destroy when ticket is archived') do
      allow_any_instance_of(DataTypeValidator).to(receive(:valid_type?).and_return(true))
      @request.env['CONTENT_TYPE'] = 'multipart/form-data'
      ticket = create_ticket({}, @create_group)
      ticket.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary), description: Faker::Lorem.characters(number: 10))
      ticket.save
      attachment_id = ticket.attachments.first.id
      allow_any_instance_of(Helpdesk::Ticket).to(receive(:archive_ticket?).and_return(true))
      delete(:destroy, construct_params(id: attachment_id, ticket_id: ticket.display_id))
      expect(response.status).to eq(403)
    end

    it('check conv attachment destroy') do
      params = ticket_params_wo_attach
      ticket = create_ticket(params)
      note = FactoryBot.build(:helpdesk_note, account_id: @account.id, user_id: @agent.id, notable_type: 'Helpdesk::Ticket', notable_id: ticket.id)
      note.attachments.build(:content => fixture_file_upload("/attachment.txt", "text/plain", :binary), :description => Faker::Lorem.characters(number: 10), :account_id => @account.id)
      note.save
      attachment_id = note.attachments.first.id
      expect((note.reload.attachments.count == 1)).to(be_truthy)
      delete(:destroy, construct_params(id: attachment_id, conversation_id: note.id))
      expect((note.reload.attachments.count == 0)).to(be_truthy)
    end

    it('check invalid convo') do
      params = ticket_params_wo_attach
      ticket = create_ticket(params)
      note = FactoryBot.build(:helpdesk_note, account_id: @account.id, user_id: @agent.id, notable_type: 'Helpdesk::Ticket', notable_id: ticket.id)
      note.attachments.build(:content => fixture_file_upload("/attachment.txt", "text/plain", :binary), :description => Faker::Lorem.characters(number: 10), :account_id => @account.id)
      note.save
      attachment_id = note.attachments.first.id
      delete(:destroy, construct_params(id: attachment_id, conversation_id: -1))
      assert_response(403)
    end

    it('check invalid ticket') do
      allow_any_instance_of(DataTypeValidator).to(receive(:valid_type?).and_return(true))
      @request.env["CONTENT_TYPE"] = "multipart/form-data"
      ticket = create_ticket({}, @create_group)
      ticket.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary), description: Faker::Lorem.characters(number: 10))
      ticket.save
      attachment_id = ticket.attachments.first.id
      delete(:destroy, construct_params(id: attachment_id, ticket_id: -1))
      assert_response(403)
    end

    it('check convo access error') do
      params = ticket_params_wo_attach
      ticket = create_ticket(params)
      note = FactoryBot.build(:helpdesk_note, account_id: @account.id, user_id: @agent.id, notable_type: 'Helpdesk::Ticket', notable_id: ticket.id)
      note.attachments.build(:content => fixture_file_upload("/attachment.txt", "text/plain", :binary), :description => Faker::Lorem.characters(number: 10), :account_id => @account.id)
      note.save
      attachment_id = note.attachments.first.id
      allow(@controller).to(receive(:delete_note_attachment?).and_return(false))
      allow_any_instance_of(User).to(receive(:has_ticket_permission?).and_return(false))
      delete(:destroy, construct_params(id: attachment_id, conversation_id: note.id))

      assert_response(403)
      expect((note.reload.attachments.count == 1)).to(be_truthy)
    end

    it('check ticket access error') do
      allow_any_instance_of(DataTypeValidator).to(receive(:valid_type?).and_return(true))
      @request.env['CONTENT_TYPE'] = 'multipart/form-data'
      ticket = create_ticket({}, @create_group)
      ticket.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary), description: Faker::Lorem.characters(number: 10))
      ticket.save
      attachment_id = ticket.attachments.first.id

      allow_any_instance_of(User).to(receive(:privilege?).with(:edit_ticket_properties).and_return(false))
      delete(:destroy, construct_params(id: attachment_id, ticket_id: -1))

      assert_response(403)
      expect((ticket.reload.attachments.count == 1)).to(be_truthy)
    end

    it('render response error') do
      @controller.response = ActionDispatch::TestResponse.new
      @controller.request = request
      params = ticket_params_wo_attach
      ticket = create_ticket(params, @create_group)
      @controller.instance_variable_set(:@attachable, ticket)
      expect { @controller.send(:render_business_rule_error) }.to_not(raise_error)
    end

    def ticket_params_wo_attach
      cc_emails = [Faker::Internet.email, Faker::Internet.email]
      subject = Faker::Lorem.words(number: 10).join(" ")
      description = Faker::Lorem.paragraph
      email = Faker::Internet.email
      tags = [Faker::Name.name, Faker::Name.name]
      @create_group ||= create_group_with_agents(@account, agent_list: [@agent.id])
      {
        email: email,
        cc_emails: cc_emails,
        description: description,
        subject: subject,
        priority: 2,
        status: 3,
        type: 'Incident',
        responder_id: @agent.id,
        source: 1,
        tags: tags,
        due_by: 14.days.since.iso8601,
        fr_due_by: 1.day.since.iso8601,
        group_id: @create_group.id
      }
    end

    def ticket_params_hash
      cc_emails = [Faker::Internet.email, Faker::Internet.email]
      subject = Faker::Lorem.words(number: 10).join(" ")
      description = Faker::Lorem.paragraph
      email = Faker::Internet.email
      tags = [Faker::Name.name, Faker::Name.name]
      file = fixture_file_upload("/attachment.txt", "plain/text", :binary)
      @create_group ||= create_group_with_agents(@account, agent_list: [@agent.id])
      params_hash = {
        email: email,
        cc_emails: cc_emails,
        description: description,
        subject: subject,
        priority: 2,
        status: 3,
        type: 'Incident',
        responder_id: @agent.id,
        source: 1,
        tags: tags,
        due_by: 14.days.since.iso8601,
        fr_due_by: 1.day.since.iso8601,
        group_id: @create_group.id,
        attachments: {
          resource: file,
          description: Faker::Lorem.characters(number: 10)
        }
      }
      params_hash
    end
  end
end
