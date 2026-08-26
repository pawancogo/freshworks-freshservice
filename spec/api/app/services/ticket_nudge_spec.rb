# frozen_string_literal: true
require 'spec_helper'

RSpec.describe TicketNudge do
  include TicketHelper
  include NoteTestHelper
  include WorkspaceHelper
  include BusinessRuleHelper
  before do
    @account = @account.make_current
    @user = User.first.make_current
  end

  describe '#nudge_ticket_summary?' do
    context 'when user does not have copilot_abilities_role' do
      it 'returns false' do
        allow_any_instance_of(User).to receive(:copilot_abilities_role?).and_return(false)
        response = TicketNudge.new.nudge_ticket_summary?
        expect(response).to eq(false)
      end
    end
    context 'when tickets with minimum conversations present' do
      context 'when tickets have ticket summary lesser than or equal to MIN_TICKET_COUNT' do
        it 'returns true' do
          allow_any_instance_of(User).to receive(:copilot_abilities_role?).and_return(true)
          tickets = Array.new(3) { create_ticket(responder_id: @user.id) }
          tickets.flat_map { |ticket| Array.new(3) { create_note(ticket_id: ticket.id) } }
          response = TicketNudge.new.nudge_ticket_summary?
          expect(response).to eq(true)
        end
      end
    end
    context 'when tickets do not have minimum required conversations' do
      it 'returns false' do
        allow_any_instance_of(User).to receive(:copilot_abilities_role?).and_return(true)
        tickets = Array.new(3) { create_ticket(responder_id: @user.id) }
        3.times { create_note(ticket_id: tickets.first.id) }
        response = TicketNudge.new.nudge_ticket_summary?
        expect(response).to eq(false)
      end
    end
  end

  describe '#nudge_reply_suggester?' do
    context 'when user does not have copilot_abilities_role' do
      it 'returns false' do
        allow_any_instance_of(User).to receive(:copilot_abilities_role?).and_return(false)
        response = TicketNudge.new.nudge_reply_suggester?
        expect(response).to eq(false)
      end
    end
    context 'when tickets with minimum conversations present' do
      context 'when tickets have reply suggester lesser than or equal to MIN_TICKET_COUNT' do
        it 'returns true' do
          allow_any_instance_of(User).to receive(:copilot_abilities_role?).and_return(true)
          tickets = Array.new(3) { create_ticket(responder_id: @user.id) }
          tickets.flat_map { |ticket| Array.new(3) { create_note(ticket_id: ticket.id) } }
          response = TicketNudge.new.nudge_reply_suggester?
          expect(response).to eq(true)
        end
      end
      context 'when tickets have reply suggester more than MIN_TICKET_COUNT' do
        it 'returns false' do
          allow_any_instance_of(User).to receive(:copilot_abilities_role?).and_return(true)
          tickets = Array.new(3) do
            ticket = create_ticket(responder_id: @user.id)
            ticket.response_suggestion_info = {generated: true}
            ticket.save!
            ticket
          end
          tickets.flat_map { |ticket| Array.new(3) { create_note(ticket_id: ticket.id) } }
          response = TicketNudge.new.nudge_reply_suggester?
          expect(response).to eq(false)
        end
      end
    end
    context 'when tickets do not have minimum required conversations' do
      it 'returns false' do
        allow_any_instance_of(User).to receive(:copilot_abilities_role?).and_return(true)
        tickets = Array.new(3) { create_ticket(responder_id: @user.id) }
        3.times { create_note(ticket_id: tickets.first.id) }
        response = TicketNudge.new.nudge_reply_suggester?
        expect(response).to eq(false)
      end
    end
  end

  describe '#nudge_resolution_note?' do
    context 'when user does not have copilot_abilities_role' do
      it 'returns false' do
        allow_any_instance_of(User).to receive(:copilot_abilities_role?).and_return(false)
        response = TicketNudge.new.nudge_resolution_note?
        expect(response).to eq(false)
      end
    end
    context 'when minimum resolved and closed tickets present' do
      context 'when tickets have resolution notes lesser than or equal to MIN_TICKET_COUNT' do
        it 'returns true' do
          allow_any_instance_of(User).to receive(:copilot_abilities_role?).and_return(true)
          tickets = Array.new(3) do
            ticket = build_ticket(responder_id: @user.id, status: 5)
            ticket.save_ticket
            ticket
          end
          tickets.flat_map { |ticket| Array.new(3) { create_note(ticket_id: ticket.id) } }
          response = TicketNudge.new.nudge_resolution_note?
          expect(response).to eq(true)
        end
      end
      context 'when tickets have resolution notes more than MIN_TICKET_COUNT' do
        it 'returns false' do
          allow_any_instance_of(User).to receive(:copilot_abilities_role?).and_return(true)
          tickets = Array.new(3) { create_ticket(responder_id: @user.id, status: 5, resolution_note: 'Resolution notes') }
          tickets.flat_map { |ticket| Array.new(3) { create_note(ticket_id: ticket.id) } }
          response = TicketNudge.new.nudge_resolution_note?
          expect(response).to eq(false)
        end
      end
    end
    context 'when minimum resolved and closed tickets not present' do
      it 'returns false' do
        allow_any_instance_of(User).to receive(:copilot_abilities_role?).and_return(true)
        tickets = Array.new(3) { create_ticket(responder_id: @user.id) }
        3.times { create_note(ticket_id: tickets.first.id) }
        response = TicketNudge.new.nudge_resolution_note?
        expect(response).to eq(false)
      end
    end
  end

  describe '#nudge_mandate_resolution_note?' do
    context 'when user can manage business rules' do
      context 'when the account is single workspace mode' do
        it 'returns true if primary workspace does not have resolution note mandated' do
          @account.workspaces.each { |workspace| workspace.business_rules.each { |rule| rule.update!(state: 2) } }
          expect(TicketNudge.new.nudge_mandate_resolution_note?).to eq(true)
        end
      end
      context 'when the account is multi workspace mode' do
        it 'returns true if global and primary workspace does not have resolution note mandated' do
          allow(Workspace).to(receive(:single_workspace_mode).and_return(false))
          workspace = create_workspaces({state: Workspace::WORKSPACE_STATE[:active], primary: true}).make_current
          @account.workspaces.each { |workspace| workspace.business_rules.each { |rule| rule.update!(state: 2) } }
          create_business_rule({state: Workspace::WORKSPACE_STATE[:active], flag: 3, workspace_id: workspace.display_id, rule_data: {action_data: {action: [{name: ['test message'], property: 'message'}]}, condition_data: {any: [{name: 'status', value: '1', operator: 'is', evaluate_on: 'change'}, {name: 'email', value: @user.email, operator: 'is', evaluate_on: 'current_user'}]}}})
          expect(TicketNudge.new.nudge_mandate_resolution_note?).to eq(true)
        end
      end
    end
    context 'when user can not manage business rules' do
      it 'returns false' do
        allow_any_instance_of(User).to receive(:privilege?).and_call_original
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_dispatch_rules, nil, anything).and_return(false)
        expect(TicketNudge.new.nudge_mandate_resolution_note?).to eq(false)
      end
    end
  end
  describe '#user_with_copilot_abilities?' do
    it 'returns cached value if value is set' do
      ticket_nudge = TicketNudge.new
      ticket_nudge.instance_variable_set(:@user_with_copilot_abilities, false)
      expect(ticket_nudge.send(:user_with_copilot_abilities?)).to eq(false)
    end
  end
  describe '#tickets_with_min_conv?' do
    it 'returns cached value if value is set' do
      ticket_nudge = TicketNudge.new
      ticket_nudge.instance_variable_set(:@tickets_with_min_conv, false)
      expect(ticket_nudge.send(:tickets_with_min_conv?)).to eq(false)
    end
  end
end
