# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ServiceBot::Msteams::ButtonsHelper do
  include TicketHelper
  include Itil::ApprovalHelper
  include Itil::ChangeHelper
  include RolesHelper

  let(:obj) { described_class }

  before_all do
    @requester = add_new_user(@account, { active: true })
    @agent = add_test_agent(@account, { role: @account.roles.find_by(name: 'Admin')&.id })
    @account.main_portal_from_cache.make_current
  end

  describe '#ticket_agent_update' do
    context 'when ticket available for user' do
      it 'sends ticket card' do
        manage_user_role = create_role(name: Faker::Name.name, privilege_list: %w(manage_tickets reply_ticket view_admin create_changes edit_changes))
        user = add_test_agent(@account, role: manage_user_role.id)
        user.make_current
        ticket = create_ticket(ticket_type: 'Service Request')
        parameters = { ticket: ticket }
        expect(obj.new(params: parameters).send(:conversation_reply_button)).to eq({ action_id: "FS_SERVICE_BOT_MSTEAMS_OPEN_CONVERSATION_FORM_IN_DM", title: "conversation_reply", value: { ticket_id: ticket.display_id } })
      end
    end

    context 'when approval status button is requested for approval already completed' do
      it 'does not return approval status button' do
        @agent.make_current
        ticket = create_ticket(ticket_type: 'Service Request')
        current_approval = create_service_request_approval(approvable: ticket, member_id: add_new_user(@account).id, status: 2)
        parameters = { ticket: ticket, approval: current_approval }
        expect(obj.new(params: parameters).send(:approval_approval_status_button)).to be nil
      end
    end

    context 'when approve button is requested for approval in completed state' do
      it 'does not return approve button' do
        @agent.make_current
        ticket = create_ticket(ticket_type: 'Service Request')
        current_approval = create_service_request_approval(approvable: ticket, member_id: add_new_user(@account).id, status: 2)
        parameters = { ticket: ticket, approval: current_approval }
        expect(obj.new(params: parameters).send(:approve_button)).to be nil
      end
    end

    context 'when approve button is requested for approval in requested state' do
      it 'returns approve button' do
        @agent.make_current
        ticket = create_ticket(ticket_type: 'Service Request')
        current_approval = create_service_request_approval(approvable: ticket, member_id: add_new_user(@account).id)
        parameters = { approval: current_approval }
        expect(obj.new(params: parameters).send(:approve_button)).to eq({ action_id: "FS_SERVICE_BOT_MSTEAMS_OPEN_APPROVAL_FORM_IN_DM", title: "approve", value: { approval_id: current_approval.id, approval_action: "approval_approve", approvable_type: "Helpdesk::Ticket" } })
      end
    end

    context 'when reject button is requested for approval in completed state' do
      it 'does not return reject button' do
        @agent.make_current
        ticket = create_ticket(ticket_type: 'Service Request')
        current_approval = create_service_request_approval(approvable: ticket, member_id: add_new_user(@account).id, status: 2)
        parameters = { ticket: ticket, approval: current_approval }
        expect(obj.new(params: parameters).send(:reject_button)).to be nil
      end
    end

    context 'when reply button is requested for ticket when user does not have access for replying' do
      it 'does not return reply button' do
        @agent.make_current
        allow_any_instance_of(ServiceBot::Msteams::ButtonsHelper).to receive(:reply_access?).and_return(false)
        allow_any_instance_of(ServiceBot::Msteams::ButtonsHelper).to receive(:private_note_access?).and_return(false)
        ticket = create_ticket(ticket_type: 'Service Request')
        parameters = { ticket: ticket }
        expect(obj.new(params: parameters).send(:conversation_reply_button)).to be nil
      end
    end
  end

  context 'when reply button is requested for ticket when user have access for replying in change ticket' do
    it 'does return reply button' do
      requester = add_new_user(@account).make_current
      change = create_change({ requester_id: requester.id })
      parameters = { ticket: change }
      expect(obj.new(params: parameters).send(:conversation_change_reply_button)[:title]).to eq("conversation_reply")
    end
  end

  context 'when reply button is requested for change ticket when user not have access for replying' do
    it 'does not return reply button' do
      @agent.make_current
      allow_any_instance_of(ServiceBot::Actions::ButtonAccessHelper).to receive(:agent_change_access?).and_return(false)
      allow_any_instance_of(ServiceBot::Actions::ButtonAccessHelper).to receive(:requester_change_access?).and_return(false)
      change = create_change({ requester_id: add_new_user(@account).id })
      parameters = { ticket: change }
      expect(obj.new(params: parameters).construct_buttons_list([:conversation_change_reply])).to eq([])
    end
  end
end
