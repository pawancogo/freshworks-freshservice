# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Tickets::EmailTicketCallbackService, type: :service do
  include TicketHelper
  include WorkspaceHelper
  include Redis::OthersRedis
  include Itil::RedisKeys
  include ::GroupsTestHelper

  let(:service) { described_class.new(ticket, context) }
  let(:context) { :update }

  before do
    allow(Account.current).to receive(:esm_ws_email_collab_v1?).and_return(true)
    allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
    allow_any_instance_of(Account).to receive(:business_workspace?).and_return(false)
    @it_workspace = Workspace.primary_workspace
    @hr_workspace = create_workspaces(
      name: 'hr',
      state: Workspace::WORKSPACE_STATE[:active],
      primary: false
    )
    allow_any_instance_of(Helpdesk::Ticket).to receive(:email_ticket?).and_return(true)
    EMAIL_TICKET_ID_WORKSPACE = 'EMAIL_TICKET_ID_V2:%{account_id}:%{message_id}'
    allow(User).to receive(:current).and_return(User.new())
  end

  describe '#call' do
    context 'call' do
      let(:ticket) { create_ticket(workspace_id: @it_workspace.display_id) }
      it 'evaluates the case statement for context nil' do
        expect { described_class.new(ticket, nil).call }.not_to raise_error
      end
    end

    context 'when context is :create' do
      let(:context) { :create }
      let(:ticket) { create_ticket(workspace_id: @it_workspace.display_id) }

      it 'calls add_note_for_emails_in_same_workspace' do
        expect(service).to receive(:add_note_for_emails_in_same_workspace)
        service.call
      end
    end

    context 'when context is :update' do
      let(:ticket) { create_ticket(workspace_id: @it_workspace.display_id) }

      it 'calls handle_movement_for_email_ticket and add_ticket_note_on_restore' do
        expect(service).to receive(:handle_movement_for_email_ticket)
        expect(service).to receive(:add_ticket_note_on_restore)
        service.call
      end
    end
  end

  describe '#handle_movement_for_email_ticket' do
    let(:ticket) { create_ticket(workspace_id: @it_workspace.display_id) }
    let(:other_ticket) { create_ticket(workspace_id: @hr_workspace.display_id) }

    before do
      allow(ticket).to receive(:saved_change_to_workspace_id?).and_return(true)
      allow(ticket).to receive(:saved_change_to_workspace_id).and_return([@it_workspace.display_id, @hr_workspace.display_id])
    end

    it 'updates redis mapping for email ticket whenever ticket movement happens' do
      allow(service).to receive(:parent_email_message_id).and_return('msgid1')
      mocked_redis_mapping = { "#{@hr_workspace.display_id}" => "#{ticket.display_id}:msgid1" }
      allow(service).to receive(:email_thread_ticket_mapping).and_return(mocked_redis_mapping)

      expect(service).to receive(:update_redis_for_ticket_movement).with(mocked_redis_mapping, @it_workspace.display_id, @hr_workspace.display_id, [ticket.display_id.to_s])
      service.send(:handle_movement_for_email_ticket)
    end

    it 'adds private note to other ticket in the same workspace when ticket is moved' do
      allow_any_instance_of(Helpdesk::Ticket).to receive(:friendly_reply_email).and_return(@account.primary_email_config.friendly_email)
      allow(service).to receive(:parent_email_message_id).and_return('msgid1')
      mocked_redis_mapping = {
        '2' => "#{ticket.display_id}:msgid1",
        @hr_workspace.display_id.to_s => "#{other_ticket.display_id}:msgid1"
      }
      allow(service).to receive(:email_thread_ticket_mapping).and_return(mocked_redis_mapping)

      # Mock the tickets_in_ws method to return multiple tickets
      allow(service).to receive(:tickets_in_ws).and_return([[ticket, other_ticket], [ticket.display_id.to_s, other_ticket.display_id.to_s]])

      expect(SidekiqWorker).to receive(:enqueue).with(Ticket::AddPrivateNoteWorker, hash_including(:ticket_ids, :note))
      service.send(:handle_movement_for_email_ticket)
    end

    it 'returns early if no workspace change detected' do
      allow(ticket).to receive(:saved_change_to_workspace_id?).and_return(false)

      expect(service).not_to receive(:email_thread_ticket_mapping)
      service.send(:handle_movement_for_email_ticket)
    end

    it 'returns early if tickets_hash is blank' do
      allow(service).to receive(:email_thread_ticket_mapping).and_return(nil)

      expect(service).not_to receive(:tickets_in_ws)
      service.send(:handle_movement_for_email_ticket)
    end
  end

  describe '#add_ticket_note_on_restore' do
    let(:ticket) { create_ticket(workspace_id: @it_workspace.display_id, deleted: true) }
    let(:other_ticket) { create_ticket(workspace_id: @hr_workspace.display_id) }

    it 'does not process if ticket is not being restored' do
      allow(ticket).to receive(:saved_change_to_deleted?).and_return(false)

      expect(service).not_to receive(:email_thread_ticket_mapping)
      service.send(:add_ticket_note_on_restore)
    end

    it 'does not process if ticket is still deleted' do
      allow(ticket).to receive(:saved_change_to_deleted?).and_return(true)
      allow(ticket).to receive(:deleted).and_return(true)

      expect(service).not_to receive(:email_thread_ticket_mapping)
      service.send(:add_ticket_note_on_restore)
    end

    it 'adds a note when deleted ticket is restored and there are duplicate tickets' do
      allow(ticket).to receive(:saved_change_to_deleted?).and_return(true)
      allow(ticket).to receive(:deleted).and_return(false)
      allow(service).to receive(:parent_email_message_id).and_return('msgid1')

      mocked_redis_mapping = {
        '2' => "#{ticket.display_id}:msgid1",
        @hr_workspace.display_id.to_s => "#{other_ticket.display_id}:msgid1"
      }
      allow(service).to receive(:email_thread_ticket_mapping).and_return(mocked_redis_mapping)
      allow(service).to receive(:tickets_in_ws).and_return([[ticket, other_ticket], [ticket.display_id.to_s, other_ticket.display_id.to_s]])

      expect(SidekiqWorker).to receive(:enqueue).with(Ticket::AddPrivateNoteWorker, hash_including(:ticket_ids, :note))
      service.send(:add_ticket_note_on_restore)
    end

    it 'returns early if only one ticket in workspace' do
      allow(ticket).to receive(:saved_change_to_deleted?).and_return(true)
      allow(ticket).to receive(:deleted).and_return(false)
      allow(service).to receive(:email_thread_ticket_mapping).and_return({ '2' => "#{ticket.display_id}:msgid1" })
      allow(service).to receive(:tickets_in_ws).and_return([[ticket], [ticket.display_id.to_s]])

      expect(service).not_to receive(:add_notes_for_tickets_in_same_workspace)
      service.send(:add_ticket_note_on_restore)
    end

    it 'returns early if tickets_hash is blank' do
      allow(ticket).to receive(:saved_change_to_deleted?).and_return(true)
      allow(ticket).to receive(:deleted).and_return(false)
      allow(service).to receive(:email_thread_ticket_mapping).and_return(nil)

      expect(service).not_to receive(:tickets_in_ws)
      service.send(:add_ticket_note_on_restore)
    end

  end

  describe '#add_note_for_emails_in_same_workspace' do
    let(:context) { :create }
    let(:ticket) { create_ticket(workspace_id: @it_workspace.display_id, to_emails: [Faker::Internet.email]) }
    let(:note_content) { 'Test private note' }
    let(:worker) {  Ticket::AddPrivateNoteWorker.new }
    let(:args) { { ticket_ids: [ticket.id], note: note_content } }
    let(:exception) { StandardError.new('Test error') }

    it 'triggers private note worker if multiple email configs exist for the same workspace' do
      email_config1 = Account.current.email_configs.create!(to_email: 'test1@example.com', reply_email: 'test1@example.com', workspace_id: @it_workspace.display_id)
      email_config2 = Account.current.email_configs.create!(to_email: 'test2@example.com', reply_email: 'test2@example.com', workspace_id: @it_workspace.display_id)
      allow(SidekiqWorker).to receive(:enqueue)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:to_emails).and_return(['test1@example.com', 'test2@example.com', 'test3@example.com'])
      allow(Account.current).to receive(:email_configs).and_return(double(includes: double(where: [email_config1, email_config2])))
      allow(ticket).to receive(:email_config).and_return(email_config1)
      expect(SidekiqWorker).to receive(:enqueue).with(
        Ticket::AddPrivateNoteWorker,
        hash_including(
          ticket_ids: [ticket.id],
          note: anything,
          user_id: Account.current.system_user_from_cache.id
        )
      )
      service.send(:add_note_for_emails_in_same_workspace)
    ensure
      email_config1.destroy
      email_config2.destroy
    end

    it 'adds private note to the ticket when private note worker is triggered' do
      allow(User).to receive(:current).and_return(User.new(id: 1, name: 'Test User'))
      worker.perform(args)
      ticket.reload
      ticket.notes.reload
      note = ticket.notes.last
      expect(note.body_html).to include(note_content)
      expect(note.private).to be true
    end

    it 'calls handle_error when an exception is raised' do
      allow(worker).to receive(:add_private_note_for_ticket).and_raise(StandardError.new('Test error'))
      allow(Rails.logger).to receive(:error)
      expect(Rails.logger).to receive(:error).with(
        "Error while adding private note to ticket - #{ticket.id}. Exception: StandardError Message: Test error"
      )
      worker.perform(ticket_ids: [ticket.id], note: 'Sample note')
    end

    it 'does not add a note if less than two email configs exist' do
      allow_any_instance_of(Helpdesk::Ticket).to receive(:to_emails).and_return(['test1@example.com'])
      allow(Account.current).to receive(:email_configs).and_return(double(includes: double(where: [double('EmailConfig')])))

      expect(SidekiqWorker).not_to receive(:enqueue).with(Ticket::AddPrivateNoteWorker, anything)
      service.send(:add_note_for_emails_in_same_workspace)
    end

    it 'does not add a note if only one email address provided' do
      allow_any_instance_of(Helpdesk::Ticket).to receive(:to_emails).and_return(['test1@example.com'])
      allow(ticket).to receive(:cc_email).and_return({})

      expect(Account.current).not_to receive(:email_configs)
      service.send(:add_note_for_emails_in_same_workspace)
    end

    it 'does not enqueue a note worker if ticket_urls is blank' do
      tickets = []
      allow(service).to receive(:tickets_in_ws).and_return([tickets, []])
      allow(I18n).to receive(:t).and_call_original

      expect(SidekiqWorker).not_to receive(:enqueue)
      service.send(:add_notes_for_tickets_in_same_workspace, tickets)
    end
  end

  describe '#note_content_for_multiple_emails_within_same_ws' do
    let(:ticket) { create_ticket(workspace_id: @it_workspace.display_id) }

    it 'generates correct note content with group information' do
      group = create_group(Account.current)
      email_config1 = Account.current.email_configs.create!(to_email: 'test11@example.com', reply_email: 'test11@example.com', workspace_id: @it_workspace.display_id, group: group)
      email_config2 = Account.current.email_configs.create!(to_email: 'test22@example.com', reply_email: 'test22@example.com', workspace_id: @it_workspace.display_id)
      allow(ticket).to receive(:email_config).and_return(email_config1)
      allow(I18n).to receive(:t).and_call_original
      allow(I18n).to receive(:t).with('helpdesk.tickets.note.agent_grp_mapped_address', anything).and_return('Config with group')
      allow(I18n).to receive(:t).with('helpdesk.tickets.note.no_agent_grp_mapped_address', anything).and_return('Config without group')
      allow(I18n).to receive(:t).with('helpdesk.tickets.note.creation_notice_html', anything).and_return('Final notice')

      result = service.send(:note_content_for_multiple_emails_within_same_ws, {'it@frsh.com': email_config1, 'hr@frsh.com': email_config2})
      expect(result).to eq('Final notice')
    ensure
      email_config1.destroy
      email_config2.destroy
    end
  end

  describe 'private methods' do
    let(:ticket) { create_ticket(workspace_id: @it_workspace.display_id) }

    describe '#parent_email_message_id' do
      it 'returns the first message id from header_info' do
        allow(ticket).to receive(:header_info).and_return({ message_ids: %w[msg1 msg2] })

        result = service.send(:parent_email_message_id)
        expect(result).to eq('msg1')
      end

      it 'returns nil if no message_ids present' do
        allow(ticket).to receive(:header_info).and_return({ message_ids: [] })

        result = service.send(:parent_email_message_id)
        expect(result).to be_nil
      end
    end

    describe '#email_thread_ticket_mapping' do
      it 'returns nil if tickets_hash has default key' do
        allow(WorkspaceStrategies::Helpers::EmailTicket).to receive(:fetch).and_return({ 'default' => 'value' })

        result = service.send(:email_thread_ticket_mapping)
        expect(result).to be_nil
      end

      it 'returns tickets_hash if valid' do
        valid_hash = { '1' => 'ticket1:msg1' }
        allow(WorkspaceStrategies::Helpers::EmailTicket).to receive(:fetch).and_return(valid_hash)
        allow(service).to receive(:parent_email_message_id).and_return('msg1')

        result = service.send(:email_thread_ticket_mapping)
        expect(result).to eq(valid_hash)
      end
    end

    describe '#note_content_for_multiple_emails_within_same_ws' do
      context 'when email sent to multiple custom emails within the same workspace' do
        it 'returns reply_email of the email_config' do
          email_config = Account.current.email_configs.create!(to_email: 'ticket2@example.com', reply_email: 'support2@example.com', workspace_id: @it_workspace.display_id)
          ticket = create_ticket(workspace_id: @it_workspace.display_id)
          allow(ticket).to receive(:email_config).and_return(email_config)
          allow(ticket).to receive(:to_email).and_return('ticket2@example.com')
          allow(email_config).to receive(:custom_mailbox).and_return(true)
          result = service.send(:assigned_address, ticket)
          expect(result).to eq('support2@example.com')
        ensure
          email_config.destroy
          ticket.destroy
        end
      end

      context 'when email sent to multiple default emails within the same workspace' do
        it 'returns to_email of the ticket' do
          email_config = Account.current.email_configs.create!(to_email: 'ticket3@example.com', reply_email: 'support3@example.com', workspace_id: @it_workspace.display_id)
          ticket = create_ticket(workspace_id: @it_workspace.display_id)
          allow(ticket).to receive(:email_config).and_return(email_config)
          allow(email_config).to receive(:custom_mailbox).and_return(false)
          allow(ticket).to receive(:to_email).and_return('ticket3@example.com')
          result = service.send(:assigned_address, ticket)
          expect(result).to eq('ticket3@example.com')
        ensure
          email_config.destroy
          ticket.destroy
        end
      end
    end

    it '#extract_emails - returns nil if address is blank' do
      expect(service.send(:extract_emails, nil)).to be_empty
    end
  end
end
