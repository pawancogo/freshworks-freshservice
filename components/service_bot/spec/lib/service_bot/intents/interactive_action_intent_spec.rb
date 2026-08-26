# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Intents::InteractiveActionIntent do
  include TicketHelper
  include Itil::ApprovalHelper
  include Catalog::ItemHelper
  include Itil::ChangeHelper
  include GroupHelper
  include Itil::ApprovalsMicroserviceHelper

  before(:each) do
    @agent.make_current
    @requester = add_new_user(@account, {})
    Account.current.main_portal_from_cache.make_current
  end

  let(:user) do
    add_test_agent(@account, { role: @account.roles.find_by(name: 'Admin')&.id })
  end

  def approval(approval_id:)
    {
      'replyToId':'1644474083472',
      'action':'approval_private_note',
      'private_note':'approval note',
      'approval_id': approval_id,
      'approval_private_note': 'test'
    }
  end

  def approval_reply_note(approval_id:)
    {
      'replyToId':'1644474083472',
      'action':'approval_reply_note',
      'private_note':'approval note',
      'approval_id': approval_id,
      'reply_note': 'test'
    }
  end

  def nil_reply_note(approval_id:)
    {
      'replyToId':'1644474083472',
      'action':'approval_reply_note',
      'private_note':'approval note',
      'approval_id': approval_id,
      'reply_note': nil
    }
  end

  def fetch_approval(approval_id:)
    {
      'replyToId':'1644474083472',
      'action':'fetch_approval',
      'approval_id': approval_id
    }
  end

  def note(ticket_id:)
    {
      'replyToId':'1644474083472',
      'action':'add_private_note',
      'private_note':'add note',
      'ticket_id': ticket_id,
      'handle_error': 'same_card',
      "private_note_text_#{ticket_id}": "test"
    }
  end

  def ticket_reply(ticket_id:, reply_note: nil)
    {
      'replyToId':'1644474083472',
      'action':'ticket_reply',
      'private_note':'add note',
      'ticket_id': ticket_id,
      'handle_error': 'same_card',
      "reply_text_#{ticket_id}": reply_note || "test"
    }
  end

  def agent_show_requested_tickets(ticket_id:)
    {
      'replyToId':'1644474083472',
      'action':'agent_show_requested_tickets',
      'status':'requested',
      'ticket_id': ticket_id
    }
  end

  def agent_show_assigned_tickets(ticket_id:)
    {
      'replyToId':'1644474083472',
      'action':'agent_show_assigned_tickets',
      'status':'resolved',
      'ticket_id': ticket_id
    }
  end

  def approval_reject(approval_id: nil, remark: nil)
    {
      'replyToId':'1644474083472',
      'action': 'approval_reject',
      'approval_id': approval_id,
      'rejected_remark': remark
    }
  end

  def approval_approve(approval_id:)
    {
      'replyToId':'1644474083472',
      'action': 'approval_approve',
      'approval_id': approval_id
    }
  end

  def  add_private_note(ticket_id:, reply_note: nil, private_note: nil, note_type:nil)
    {
      'replyToId':'1644474083472',
      'action':'ticket_reply',
      "#{note_type}_note":'add note',
      'ticket_id': ticket_id,
      'handle_error': 'new_card',
      "private_note_text_#{ticket_id}": reply_note || "test"
    }
  end

  def send_solution_suggestion_feedback(is_helpful:true, action:)
    {
      'replyToId': '1644474083472',
      'is_helpful': is_helpful,
      'query':'',
      'action': action,
    }
  end

  def filter_tickets(status:, priority:)
    {
      'replyToId': '1644474083472',
      'action': 'filter_tickets',
      'status': status,
      'priority': priority
    }
  end

  context 'when approval_note failed' do
    it 'return the default_card' do
      @agent.make_current
      ticket = create_ticket(ticket_type: 'Service Request')
      requested_approval = create_service_request_approval(approvable: ticket, member_id: @agent.id)
      allow_any_instance_of(ServiceBot::Intents::InteractiveActionIntent).to receive(:set_ticket_note).and_return(false)
      allow_any_instance_of(ServiceBot::UpdateApprovalCard).to receive(:call).and_return(true)
      approval_note = ServiceBot::Intents::InteractiveActionIntent.new(approval(approval_id: requested_approval.id)).build_response
      expect(approval_note.instance_variable_get(:@message)).to eq(I18n.t('answer_bot.approval_private_note_error'))
      expect(approval_note.instance_variable_get(:@values).keys).to eq(%i(show_button feedback_meta raise_a_ticket))
    end
  end

  context 'when approval_unavailable' do
    it 'return the default_card' do
      @agent.make_current
      approval_note = ServiceBot::Intents::InteractiveActionIntent.new(approval(approval_id: nil)).build_response
      expect(approval_note.instance_variable_get(:@message)).to eq(I18n.t('answer_bot.approval_unavailable'))
      expect(approval_note.instance_variable_get(:@values).keys).to eq(%i(show_button feedback_meta raise_a_ticket))
    end
  end

  context 'when action is why_i_cant_help_you_feedback' do
    it 'sends feedback to freddy' do
      allow_any_instance_of(ServiceBot::Freddy::Feedback).to receive(:call).and_return('success')
      args = { feedback: 'shown_irrelevant_responses', trace_id: '966d7204-9288-4eb2-9396-5308b4275944', account_id: 610000826, replyToId: '1643711228399', action: 'why_i_cant_help_you_feedback', query:'' }
      expect(ServiceBot::ResponseBuilder).to receive(:build).with({
        type: :card,
        user_message: "Sorry, I couldn't find anything. I'll let a human help you on this one.",
        data: {
          values: {
            thanks: 'Thanks for your feedback. 👍'
          },
          template: :thanks_for_feedback,
          reply_to_id: '1643711228399',
          version: '2.0'
        }
      })
      ServiceBot::Intents::InteractiveActionIntent.new(args).build_response
    end
  end

  context 'when private note is added and no validation error' do
    it 'updates ticket card' do
      allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
      @agent.make_current
      ticket = create_ticket(ticket_type: 'Service Request')
      expect_any_instance_of(ServiceBot::UpdateTicketCard).to receive(:call).once
      ServiceBot::Intents::InteractiveActionIntent.new(note(ticket_id: ticket.display_id)).build_response
    end
  end

  context 'when the user is a customer' do
    it 'send denied message and return' do
      @requester.make_current
      ticket = Helpdesk::Ticket.new(ticket_type: 'Service Request', display_id: 1)
      expect_any_instance_of(ServiceBot::UpdateTicketCard).not_to receive(:call)
      ServiceBot::Intents::InteractiveActionIntent.new(note(ticket_id: ticket.display_id)).build_response
    end
  end

  context 'when private note is invalid' do
    it 'does not update ticket card' do
      @agent.make_current
      ticket = Helpdesk::Ticket.new(ticket_type: 'Service Request', display_id: 1)
      allow_any_instance_of(ServiceBot::Helpers::NoteHelper).to receive(:valid_private_note?).and_return(false)
      expect_any_instance_of(ServiceBot::UpdateTicketCard).not_to receive(:call)
      ServiceBot::Intents::InteractiveActionIntent.new(note(ticket_id: ticket.display_id)).build_response
    end
  end

  context 'On ticket reply and no validation error' do
    it 'updates ticket card' do
      allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
      @agent.make_current
      ticket = create_ticket(ticket_type: 'Service Request')
      expect_any_instance_of(ServiceBot::UpdateTicketCard).to receive(:call).once
      ServiceBot::Intents::InteractiveActionIntent.new(ticket_reply(ticket_id: ticket.display_id)).build_response
    end
  end

  context 'when the ticket reply is invalid' do
    it 'does not update the ticket card' do
      @agent.make_current
      ticket = Helpdesk::Ticket.new(ticket_type: 'Service Request', display_id: 1)
      allow_any_instance_of(ServiceBot::Helpers::NoteHelper).to receive(:get_ticket_by_id).with(ticket.display_id).and_return(ticket)
      allow_any_instance_of(ServiceBot::Helpers::NoteHelper).to receive(:valid_ticket_reply?).with(ticket).and_return(false)
      expect_any_instance_of(ServiceBot::UpdateTicketCard).not_to receive(:call)
      ServiceBot::Intents::InteractiveActionIntent.new(ticket_reply(ticket_id: ticket.display_id)).build_response
    end
  end

  context 'when the user is a customer' do
    it 'updates note attributes accordingly' do
      @requester.make_current
      ticket = Helpdesk::Ticket.new(ticket_type: 'Service Request', display_id: 1)
      allow_any_instance_of(ServiceBot::Helpers::NoteHelper).to receive(:get_ticket_by_id).with(ticket.display_id).and_return(ticket)
      expect_any_instance_of(ServiceBot::UpdateTicketCard).to receive(:call).once
      ServiceBot::Intents::InteractiveActionIntent.new(ticket_reply(ticket_id: ticket.display_id)).build_response
    end
  end

  context 'On submitting empty reply' do
    it 'should show the ticket card with error text' do
      @agent.make_current
      ticket = create_ticket(ticket_type: 'Service Request')
      error_msg = I18n.t('answer_bot.ticket_reply_err')
      ticket_reply = ServiceBot::Intents::InteractiveActionIntent.new(ticket_reply(ticket_id: ticket.display_id, reply_note: " "))
      build_response = ticket_reply.build_ticket_response(ticket, error_msg)
      expect(ticket_reply.valid_ticket_reply?(ticket)).to eq(nil)
    end
  end

  context 'when approval_action is performed' do
    context 'when approval action is invalid' do
      it 'updates approval card with already completed message when approval is completed' do
        allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(false)
        allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
        current_approval = create_approval(status: 2)
        response = ServiceBot::Intents::InteractiveActionIntent.new(approval_approve(approval_id: current_approval.id)).build_response
        expect(response.instance_variable_get(:@values).dig(:meta, :approval_completed)).to be true
      end

      it 'updates approval card with already completed message and status is peer responded' do
        allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
        current_approval = create_approval(status: 5)
        response = ServiceBot::Intents::InteractiveActionIntent.new(approval_approve(approval_id: current_approval.id)).build_response
        expect(response.instance_variable_get(:@values).dig(:meta, :approval_completed)).to be true
      end

      it 'updates approval card with remark mandatory message when remark is not added' do
        allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
        current_approval = create_approval
        response = ServiceBot::Intents::InteractiveActionIntent.new(approval_reject(approval_id: current_approval.id)).build_response
        expect(response.instance_variable_get(:@values).dig(:meta, :error)).to eql("You cannot reject a request without adding a comment. Please add a comment and click 'Submit'")
      end

      it 'replaces the card with default card when approval is unavailable' do
        allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
        response = ServiceBot::Intents::InteractiveActionIntent.new(approval_reject).build_response
        expect(response.instance_variable_get(:@message)).to eql('You do not have access to this approval.')
      end
    end

    context 'when approval action is valid' do
      it 'returns approval success card when approval update is successful for approve request' do
        allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
        allow_any_instance_of(ServiceBot::Services::SaveApprovalAction).to receive(:update_approval).and_return(true)
        current_approval = create_approval
        response = ServiceBot::Intents::InteractiveActionIntent.new(approval_approve(approval_id: current_approval.id)).build_response
        expect(response.instance_variable_get(:@values).dig(:meta, :action_success)).to be true
      end

      it 'returns approval success card when approval update is successful for reject request' do
        allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
        allow_any_instance_of(ServiceBot::Services::SaveApprovalAction).to receive(:update_approval).and_return(true)
        current_approval = create_approval
        response = ServiceBot::Intents::InteractiveActionIntent.new(approval_reject(approval_id: current_approval.id, remark: 'test remark')).build_response
        expect(response.instance_variable_get(:@values).dig(:meta, :action_success)).to be true
      end

      it 'returns try again message when approval update fails' do
        allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
        allow_any_instance_of(ServiceBot::Services::SaveApprovalAction).to receive(:update_approval).and_return(false)
        current_approval = create_approval
        response = ServiceBot::Intents::InteractiveActionIntent.new(approval_approve(approval_id: current_approval.id)).build_response
        expect(response.instance_variable_get(:@message)).to eql('Sorry! 😪 I came across a minor glitch while processing your request. Could you please try again?')
      end
    end
  end

  def proxy_obj
    Faraday::Response.new(status: 200, body: {})
  end

  context 'when approval private note is added and no validation error' do
    it 'updates approval card' do
      allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
      @agent.make_current
      ticket = create_ticket(ticket_type: 'Service Request')
      requested_approval = create_service_request_approval(approvable: ticket, member_id: @agent.id)
      expect_any_instance_of(ServiceBot::UpdateApprovalCard).to receive(:call).once
      ServiceBot::Intents::InteractiveActionIntent.new(approval(approval_id: requested_approval.id)).build_response
    end
  end

  context 'when approval reply note is added and no validation error' do
    it 'updates approval card' do
      allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
      @agent.make_current
      ticket = create_ticket(ticket_type: 'Service Request')
      requested_approval = create_service_request_approval(approvable: ticket, member_id: @agent.id)
      expect_any_instance_of(ServiceBot::UpdateApprovalCard).to receive(:call).once
      ServiceBot::Intents::InteractiveActionIntent.new(approval_reply_note(approval_id: requested_approval.id)).build_response
    end
  end

  context 'when there is no approval access' do
    it 'does not update approval card' do
      @agent.make_current
      ticket = create_ticket(ticket_type: 'Service Request')
      requested_approval = create_service_request_approval(approvable: ticket, member_id: @agent.id)
      allow_any_instance_of(described_class).to receive(:approval_access?).and_return(false)
      expect_any_instance_of(ServiceBot::UpdateApprovalCard).not_to receive(:call)
      ServiceBot::Intents::InteractiveActionIntent.new(approval_reply_note(approval_id: requested_approval.id)).build_response
    end
  end

  context 'when the note is empty' do
    it 'does not update approval card' do
      @agent.make_current
      ticket = create_ticket(ticket_type: 'Service Request')
      requested_approval = create_service_request_approval(approvable: ticket, member_id: @agent.id)
      allow_any_instance_of(described_class).to receive(:note_empty?).and_return(true)
      expect_any_instance_of(ServiceBot::UpdateApprovalCard).not_to receive(:call)
      ServiceBot::Intents::InteractiveActionIntent.new(approval_reply_note(approval_id: requested_approval.id)).build_response
    end
  end

  context 'when there is no access to reply note or private note' do
    it 'does not update approval card' do
      @agent.make_current
      ticket = create_ticket(ticket_type: 'Service Request')
      requested_approval = create_service_request_approval(approvable: ticket, member_id: @agent.id)
      allow_any_instance_of(ServiceBot::Helpers::ApprovalHelper).to receive(:check_user_access?).with(requested_approval).and_return({ reply_note: false, private_note: true })
      expect_any_instance_of(ServiceBot::UpdateApprovalCard).not_to receive(:call)
      ServiceBot::Intents::InteractiveActionIntent.new(approval_reply_note(approval_id: requested_approval.id)).build_response
    end
  end

  context 'when reply note is nil' do
    it 'does not update approval card' do
      @agent.make_current
      ticket = create_ticket(ticket_type: 'Service Request')
      requested_approval = create_service_request_approval(approvable: ticket, member_id: @agent.id)
      expect_any_instance_of(ServiceBot::UpdateApprovalCard).not_to receive(:call)
      ServiceBot::Intents::InteractiveActionIntent.new(nil_reply_note(approval_id: requested_approval.id)).build_response
    end
  end

  context 'when approval reply note is added for a change request' do
    it 'updates approval card' do
      @agent.make_current
      change = create_change
      requested_approval = create_approval(approvable: change, member_id: @agent.id)
      expect_any_instance_of(ServiceBot::UpdateApprovalCard).to receive(:call).once
      ServiceBot::Intents::InteractiveActionIntent.new(approval_reply_note(approval_id: requested_approval.id)).build_response
    end
  end

  context 'On submitting empty reply' do
    it 'should send error text' do
      @agent.make_current
      ticket = create_ticket(ticket_type: 'Service Request')
      error_msg = I18n.t('answer_bot.ticket_reply_err')
      ticket_reply = ServiceBot::Intents::InteractiveActionIntent.new(add_private_note(ticket_id: ticket.display_id, reply_note: " ", note_type: "reply"))
      build_response = ticket_reply.build_ticket_response(ticket, error_msg)
      expect(ticket_reply.valid_private_note?(ticket)).to eq(nil)
      expect(ticket_reply.handle_blank_comment(ticket, :reply_note)).to eq(error_msg)
      expect(build_response[:meta][:error]).to eq(error_msg)
    end
  end

  context 'On submitting empty private reply' do
    it 'should send error text' do
      @agent.make_current
      ticket = create_ticket(ticket_type: 'Service Request')
      error_msg = I18n.t('answer_bot.ticket_private_note_err')
      ticket_reply = ServiceBot::Intents::InteractiveActionIntent.new(add_private_note(ticket_id: ticket.display_id, reply_note: " ", note_type: "private"))
      build_response = ticket_reply.build_ticket_response(ticket, error_msg)
      expect(ticket_reply.valid_private_note?(ticket)).to eq(nil)
      expect(ticket_reply.handle_blank_comment(ticket, :private_note)).to eq(error_msg)
      expect(build_response[:meta][:error]).to eq(error_msg)
    end
  end

  describe '#filter tickets' do
    context 'when the user is a customer or does not have privilege' do
      it 'returns access denied message' do
        @requester.make_current
        response = ServiceBot::Intents::InteractiveActionIntent.new(filter_tickets(status: 'resolved', priority: 'high')).build_response
        expect(response.instance_variable_get(:@message)).to eql(I18n.t('answer_bot.lost_privilege'))
      end
    end

    context 'when the user does not have any tickets on them' do
      it 'returns no tickets message' do
        @agent.make_current
        response = ServiceBot::Intents::InteractiveActionIntent.new(filter_tickets(status: 'resolved', priority: 'high')).build_response
        expect(response.instance_variable_get(:@message)).to eql(I18n.t('answer_bot.no_ticket_to_list'))
      end
    end

    context 'when the user has both privilege and tickets assigned but the query is empty' do
      let(:mock_tickets) do
        [
          double('Ticket', id: 101, display_id: 1, subject: 'Test Ticket 1', requester_id: @agent.id, status: 'resolved', priority: 'high', human_display_id: 1, workspace_name: 'IT', workspace_id: 2),
          double('Ticket', id: 102, display_id: 2, subject: 'Test Ticket 2', requester_id: @agent.id, status: 'resolved', priority: 'high', human_display_id: 2, workspace_name: 'IT', workspace_id: 2)
        ]
      end

      it 'returns no filters applied message when the query is empty' do
        @agent.make_current
        allow(Account).to receive_message_chain(:current, :tickets, :select, :assigned_to, :visible, :where, :order, :limit).and_return(mock_tickets)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_tickets).and_return(true)
        response = ServiceBot::Intents::InteractiveActionIntent.new(filter_tickets(status: '', priority: '')).build_response
        expect(response.instance_variable_get(:@message)).to eql(I18n.t('answer_bot.no_filter_applied'))
      end

      it 'returns the filters applied message when the query is set' do
        @agent.make_current
        allow(Account).to receive_message_chain(:current, :tickets, :select, :assigned_to, :visible, :where, :order, :limit).and_return(mock_tickets)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_tickets).and_return(true)
        allow(TicketConstants).to receive(:translate_priority_name).with(0).and_return('High')
        allow(Account).to receive_message_chain(:current, :features_included?).with(:custom_translations).and_return(true)
        allow(Account).to receive_message_chain(:current, :pirate_language?).and_return(false)
        allow(Helpdesk::TicketStatus).to receive(:status_names_by_key).with(Account.current).and_return({ 0 => 'Resolved', 1 => 'Unresolved' })
        response = ServiceBot::Intents::InteractiveActionIntent.new(filter_tickets(status: 'resolved', priority: 'high')).build_response
        expect(response.instance_variable_get(:@message)).to include(I18n.t('answer_bot.applied_filters'))
      end
    end
  end

  context 'Interactions on archived ticket' do

    before do
      @agent.make_current
      allow(Config).to receive(:archival).and_return(Config.new({config: {archive_ticket_after: 0}}))
      allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
      allow_any_instance_of(Account).to receive(:old_tickets_archived?).and_return(true)
      ticket = create_ticket(ticket_type: 'Service Request', status: 5)
      @approval = create_service_request_approval(approvable: ticket, member_id: @agent.id)
      Archive::TicketWorker.new.perform(ticket_id: ticket.id)
      @archived_ticket = Account.current.archived_tickets.find_by(ticket_id: ticket.id)
      @error_msg = I18n.t('answer_bot.cant_perform_action_on_archived_ticket')
    end

    it 'should show the ticket card with error text for archived ticket on reply addition' do
      ticket_reply = ServiceBot::Intents::InteractiveActionIntent.new(ticket_reply(ticket_id: @archived_ticket.display_id, reply_note: "Reply to archived ticket"))
      expect(ticket_reply.valid_ticket_reply?(@archived_ticket)).to eq(nil)
    end

    it 'should send validation message for archived ticket on private note addition' do
      private_note = ServiceBot::Intents::InteractiveActionIntent.new(add_private_note(ticket_id: @archived_ticket.display_id, reply_note: " private note addition to archival tkt", note_type: "private"))
      expect(private_note.valid_private_note?(@archived_ticket)).to eq(nil)
    end

    it 'should replaces the card with default card when approval is archived' do
      allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
      response = ServiceBot::Intents::InteractiveActionIntent.new(approval_reject(approval_id: @approval.id)).build_response
      expect(response.instance_variable_get(:@message)).to eql(@error_msg)
    end

    it 'updates approval card for archived approval on reply addition' do
      allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
      ServiceBot::Intents::InteractiveActionIntent.new(approval_reply_note(approval_id: @approval.id)).build_response
    end

    it 'should show the card with error text while fetching archived approval' do
      response = ServiceBot::Intents::InteractiveActionIntent.new(fetch_approval(approval_id: @approval.id)).build_response
      expect(response.instance_variable_get(:@message)).to eql(@error_msg)
    end

    it 'should able to fetching normal approval' do
      ticket = create_ticket(ticket_type: 'Service Request')
      approval = create_service_request_approval(approvable: ticket, member_id: @agent.id)
      response = ServiceBot::Intents::InteractiveActionIntent.new(fetch_approval(approval_id: approval.id)).build_response
      expect(response.instance_variable_get(:@message)).to be(nil)
    end

    it 'get ticket display_id id' do
      ticket = create_ticket(ticket_type: 'Service Request', requester_id: @agent.id)
      ticket_reply = ServiceBot::Intents::InteractiveActionIntent.new(ticket_reply(ticket_id: ticket.display_id, reply_note: "Reply to ticket"))
      expect(ticket_reply.get_ticket_by_id(@archived_ticket.display_id)).to eq(@archived_ticket)
      expect(ticket_reply.get_ticket_by_id(ticket.display_id)).to eq(ticket)
      expect(ticket_reply.get_ticket_by_id(nil)).to eq(nil)
      allow_any_instance_of(User).to receive(:agent?).and_return(false)
      expect(ticket_reply.get_ticket_by_id(ticket.display_id)).to eq(ticket)
    end

    it 'shows the requested tickets' do
      @agent.make_current
      intent_instance = ServiceBot::Intents::InteractiveActionIntent.new(agent_show_requested_tickets(ticket_id: 1))
      allow(intent_instance).to receive(:ticket_list_data)
      intent_instance.build_response
      expect(intent_instance).to have_received(:ticket_list_data).with(scope: :unresolved, status: :requested)
    end

    it 'shows the assigned tickets' do
      @agent.make_current
      intent_instance = ServiceBot::Intents::InteractiveActionIntent.new(agent_show_assigned_tickets(ticket_id: 1))
      allow(intent_instance).to receive(:assigned_ticket_list)
      allow_any_instance_of(User).to receive(:privilege?).with(:manage_tickets).and_return(true)
      intent_instance.build_response
      expect(intent_instance).to have_received(:assigned_ticket_list).with(scope: :resolved_and_closed_tickets, status: :resolved)
    end

    it 'does not show the assigned tickets and return error message instead' do
      @agent.make_current
      intent_instance = ServiceBot::Intents::InteractiveActionIntent.new(agent_show_assigned_tickets(ticket_id: 1))
      allow(intent_instance).to receive(:assigned_ticket_list)
      allow_any_instance_of(User).to receive(:privilege?).with(:manage_tickets).and_return(false)
      response = intent_instance.build_response
      expect(intent_instance).not_to have_received(:assigned_ticket_list).with(scope: :resolved_and_closed_tickets, status: :resolved)
      expect(response.instance_variable_get(:@message)).to eql(I18n.t('answer_bot.do_not_have_privilege'))
    end
  end

  context 'when solution thumbs_up_feedback is submitted' do
    it 'sends feedback to freddy' do
      allow_any_instance_of(ServiceBot::Freddy::Trace).to receive(:valid?).and_return(true)
      expect_any_instance_of(ServiceBot::Freddy::Feedback::SolutionSuggestionsFeedback).to receive(:call).once
      ServiceBot::Intents::InteractiveActionIntent.new(send_solution_suggestion_feedback(is_helpful: true, action: 'thumbs_up_feedback')).construct_response_data
    end
  end

  context 'when solution thumbs_down_feedback is submitted' do
    it 'sends feedback to freddy' do
      allow_any_instance_of(ServiceBot::Freddy::Trace).to receive(:valid?).and_return(true)
      expect_any_instance_of(ServiceBot::Freddy::Feedback::SolutionSuggestionsFeedback).to receive(:call).once
      ServiceBot::Intents::InteractiveActionIntent.new(send_solution_suggestion_feedback(is_helpful: false, action: 'thumbs_down_feedback')).construct_response_data
    end
  end

  describe 'Approvals microservice cases' do

    def rpc_name
      :UpdateApproval
    end

    def client_type
      Approvals::V1::Private::Client
    end

    def service_name
      :Private
    end

    before_all do
      Thread.current[:http_user_agent] = 'test user agent'
      @ticket = create_ticket(ticket_type: 'Service Request')
    end

    before(:each) do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).with(any_args).and_return(true)
    end

    context 'when approval action is invalid' do
      it 'updates approval card with already completed message when approval is completed' do
        allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
        current_approval = ::Approval::Record::Base.call(response: scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, user_id: user.id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]}))
        allow_any_instance_of(ServiceBot::Approval::ServiceHandler).to receive(:approval).and_return(current_approval)
        allow_any_instance_of(::Approval::ApprovalActionService).to receive(:call)
              .and_return(instance_double('Approvals::V1::ResponseHandler', success?: false, response: approval_completed_validation_message ))
        response = ServiceBot::Intents::InteractiveActionIntent.new(approval_approve(approval_id: current_approval.id)).build_response
        expect(response.instance_variable_get(:@values).dig(:meta, :approval_completed)).to be true
      end

      it 'updates approval card with already completed message when approval status is peer responded' do
        allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
        base_resp = scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, user_id: user.id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded]})
        base_resp[:approval_set] = scoped_approval_group_attributes(options: { status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]})
        current_approval = ::Approval::Record::Base.call(response: base_resp)
        allow_any_instance_of(ServiceBot::Approval::ServiceHandler).to receive(:approval).and_return(current_approval)
        allow_any_instance_of(::Approval::ApprovalActionService).to receive(:call)
              .and_return(instance_double('Approvals::V1::ResponseHandler', success?: false, response: approval_completed_validation_message ))
        response = ServiceBot::Intents::InteractiveActionIntent.new(approval_approve(approval_id: current_approval.id)).build_response
        expect(response.instance_variable_get(:@values).dig(:meta, :approval_completed)).to be true
      end

      it 'updates approval card with already completed message when both approval and group status is peer responded' do
        allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
        base_resp = scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, user_id: user.id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded]})
        base_resp[:approval_set] = scoped_approval_group_attributes(options: { status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded]})
        base_resp[:approval_chain] = scoped_approval_group_attributes(options: { status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]})
        current_approval = ::Approval::Record::Base.call(response: base_resp)
        allow_any_instance_of(ServiceBot::Approval::ServiceHandler).to receive(:approval).and_return(current_approval)
        allow_any_instance_of(::Approval::ApprovalActionService).to receive(:call)
              .and_return(instance_double('Approvals::V1::ResponseHandler', success?: false, response: approval_completed_validation_message ))
        response = ServiceBot::Intents::InteractiveActionIntent.new(approval_approve(approval_id: current_approval.id)).build_response
        expect(response.instance_variable_get(:@values).dig(:meta, :approval_completed)).to be true
      end

      it 'updates approval card with remark mandatory message when remark is not added' do
        allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
        current_approval = ::Approval::Record::Base.call(response: scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, user_id: user.id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]}))
        allow_any_instance_of(ServiceBot::Approval::ServiceHandler).to receive(:approval).and_return(current_approval)
        remark_mandatory_validation_msg = { 'description': 'Validation failed', 'errors': [ { 'field': 'approval_status', 'message': 'invalid_remark', 'code': 'invalid_value' } ] }
        allow_any_instance_of(::Approval::ApprovalActionService).to receive(:call)
              .and_return(instance_double('Approvals::V1::ResponseHandler', success?: false, response: remark_mandatory_validation_msg ))
        response = ServiceBot::Intents::InteractiveActionIntent.new(approval_reject(approval_id: current_approval.id)).build_response
        expect(response.instance_variable_get(:@values).dig(:meta, :error)).to eql("You cannot reject a request without adding a comment. Please add a comment and click 'Submit'")
      end

      it 'replaces the card with default card when approval is unavailable' do
        allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
        response = ServiceBot::Intents::InteractiveActionIntent.new(approval_reject).build_response
        expect(response.instance_variable_get(:@message)).to eql('You do not have access to this approval.')
      end
    end

    context 'when approval action is valid' do
      it 'returns approval success card when approval update is successful for approve request' do
        current_approval = ::Approval::Record::Base.call(response: scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, user_id: user.id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]}))
        allow_any_instance_of(ServiceBot::Approval::ServiceHandler).to receive(:approval).and_return(current_approval)
        mocked_response_hash = private_update_approval_microservice_response(response: private_approval_microservice_base_response(user: @agent))
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        response = ServiceBot::Intents::InteractiveActionIntent.new(approval_approve(approval_id: current_approval.id)).build_response
        expect(response.instance_variable_get(:@values).dig(:meta, :action_success)).to be true
      end

      it 'returns approval success card when approval update is successful for reject request' do
        allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
        current_approval = ::Approval::Record::Base.call(response: scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, user_id: user.id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]}))
        allow_any_instance_of(ServiceBot::Approval::ServiceHandler).to receive(:approval).and_return(current_approval)
        mocked_response_hash = private_update_approval_microservice_response(response: private_approval_microservice_base_response(user: @agent))
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        response = ServiceBot::Intents::InteractiveActionIntent.new(approval_reject(approval_id: current_approval.id, remark: 'test remark')).build_response
        expect(response.instance_variable_get(:@values).dig(:meta, :action_success)).to be true
      end

      it 'returns try again message when approval update fails' do
        allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
        allow_any_instance_of(::Approval::ApprovalActionService).to receive(:call)
               .and_return(instance_double('Approvals::V1::ResponseHandler', success?: false, response: { code: 'internal_error', message: "We're sorry, but something went wrong" } ))
        current_approval = ::Approval::Record::Base.call(response: scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, user_id: user.id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]}))
        allow_any_instance_of(ServiceBot::Approval::ServiceHandler).to receive(:approval).and_return(current_approval)
        response = ServiceBot::Intents::InteractiveActionIntent.new(approval_approve(approval_id: current_approval.id)).build_response
        expect(response.instance_variable_get(:@message)).to eql('Sorry! 😪 I came across a minor glitch while processing your request. Could you please try again?')
      end
    end
  end
end
