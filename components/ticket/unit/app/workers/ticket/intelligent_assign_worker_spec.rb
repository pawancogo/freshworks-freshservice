# frozen_string_literal: true

require "#{ROOT}/components/ticket/app/workers/ticket/intelligent_assign_worker"

RSpec.describe Ticket::IntelligentAssignWorker, type: :unit do
  let(:account) { double('Account', id: 123, system_user_from_cache: system_user, full_domain: 'test.freshservice.com') }
  let(:system_user) { double('User', id: 999, make_current: true) }
  let(:ticket) { double('Helpdesk::Ticket', display_id: 456, workspace: workspace, inspect: 'Ticket#456') }
  let(:workspace) { double('Workspace', id: 789) }
  let(:group) { double('Group', intelligent_assignment_enabled?: true) }
  let(:responder) { double('Responder') }
  let(:agent_groups) { double('AgentGroups') }
  let(:service) { double('Ticket::SuggestAndAssignService', call: true) }
  let(:tickets_relation) { double('Tickets') }
  let(:user_class) { class_double('User') }
  let(:logger) { double('Logger', info: nil, error: nil) }

  subject { described_class.new }

  before do
    stub_const('Account', class_double('Account'))
    stub_const('User', user_class)
    stub_const('Helpdesk::Ticket', class_double('Helpdesk::Ticket'))
    stub_const('Ticket::SuggestAndAssignService', class_double('Ticket::SuggestAndAssignService'))
    stub_const('IntelligentAssignment::Privileges', class_double('IntelligentAssignment::Privileges'))
    stub_const('IntelligentAssignment::Logger', class_double('IntelligentAssignment::Logger'))
    stub_const('Rails', class_double('Rails'))

    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:tickets).and_return(tickets_relation)
    allow(tickets_relation).to receive(:find_by).with(display_id: 456).and_return(ticket)
    allow(Rails).to receive(:logger).and_return(logger)
    allow(ticket).to receive(:is_a?).with(Helpdesk::Ticket).and_return(true)
    allow(ticket).to receive(:group).and_return(group)
    allow(ticket).to receive(:group_id).and_return(100)
    allow(ticket).to receive(:responder).and_return(nil)
    allow(ticket).to receive(:changed_by_observer=)
    allow(nil).to receive(:present?).and_return(false)
    allow(Ticket::SuggestAndAssignService).to receive(:new).and_return(service)
    allow(IntelligentAssignment::Privileges).to receive(:for).and_return('7')
    allow(IntelligentAssignment::Logger).to receive(:log_error)
    allow(user_class).to receive(:current).and_return(system_user)
  end

  describe '#perform' do
    let(:args) { { ticket_id: 456, system_action: true } }

    context 'when ticket is not found' do
      before do
        allow(tickets_relation).to receive(:find_by).with(display_id: 456).and_return(nil)
      end

      it 'returns without processing' do
        expect(Ticket::SuggestAndAssignService).not_to receive(:new)
        subject.perform(args)
      end
    end

    context 'when system action with valid conditions' do
      it 'builds system user context and calls service' do
        expect(system_user).to receive(:make_current)
        expect(IntelligentAssignment::Privileges).to receive(:for).with(system_user)
        expect(Ticket::SuggestAndAssignService).to receive(:new).with(
          workspace: workspace,
          entity: ticket,
          options: {
            user_id: 999,
            user_privileges: '7',
            account_id: 123,
            account_domain: 'test.freshservice.com'
          }
        ).and_return(service)
        expect(service).to receive(:call)
        expect(ticket).to receive(:changed_by_observer=).with(true)

        subject.perform(args)
      end
    end

    context 'when system action but group has IA disabled' do
      before do
        allow(group).to receive(:intelligent_assignment_enabled?).and_return(false)
      end

      it 'returns without processing' do
        expect(Ticket::SuggestAndAssignService).not_to receive(:new)
        subject.perform(args)
      end
    end

    context 'when system action but agent already in group' do
      before do
        allow(ticket).to receive(:responder).and_return(responder)
        allow(responder).to receive(:present?).and_return(true)
        allow(responder).to receive(:agent_groups).and_return(agent_groups)
        allow(agent_groups).to receive(:where).with(observer: false, group_id: 100).and_return(agent_groups)
        allow(agent_groups).to receive(:exists?).and_return(true)
      end

      it 'returns without processing' do
        expect(Ticket::SuggestAndAssignService).not_to receive(:new)
        subject.perform(args)
      end
    end

    context 'when system action with responder present but NOT in group' do
      before do
        allow(ticket).to receive(:responder).and_return(responder)
        allow(responder).to receive(:present?).and_return(true)
        allow(responder).to receive(:agent_groups).and_return(agent_groups)
        allow(agent_groups).to receive(:where).with(observer: false, group_id: 100).and_return(agent_groups)
        allow(agent_groups).to receive(:exists?).and_return(false)
      end

      it 'calls service since responder is not in target group' do
        expect(Ticket::SuggestAndAssignService).to receive(:new).and_return(service)
        expect(service).to receive(:call)
        subject.perform(args)
      end
    end

    context 'when ticket is not a Helpdesk::Ticket' do
      before do
        allow(ticket).to receive(:is_a?).with(Helpdesk::Ticket).and_return(false)
      end

      it 'returns without processing for system action' do
        expect(Ticket::SuggestAndAssignService).not_to receive(:new)
        subject.perform(args)
      end
    end

    context 'when group is nil' do
      before do
        allow(ticket).to receive(:group).and_return(nil)
      end

      it 'returns without processing for system action' do
        expect(Ticket::SuggestAndAssignService).not_to receive(:new)
        subject.perform(args)
      end
    end

    context 'when bulk action (system_action is false)' do
      let(:args) { { ticket_id: 456, system_action: false, current_user_id: 888 } }
      let(:current_user) { double('User', id: 888) }
      let(:users_relation) { double('Users') }

      before do
        allow(subject).to receive(:set_current_user)
      end

      it 'calls set_current_user and service without options' do
        expect(subject).to receive(:set_current_user).with(args)
        expect(Ticket::SuggestAndAssignService).to receive(:new).with(
          workspace: workspace,
          entity: ticket,
          options: {}
        ).and_return(service)
        expect(service).to receive(:call)

        subject.perform(args)
      end
    end

    context 'when service raises an error' do
      let(:error) { StandardError.new('Test error') }

      before do
        allow(service).to receive(:call).and_raise(error)
      end

      it 'logs error and re-raises' do
        expect(IntelligentAssignment::Logger).to receive(:log_error).with(
          exception: error,
          description: 'Route-IQ assignment failed for ticket 456',
          current_account_id: 123
        )

        expect { subject.perform(args) }.to raise_error(StandardError, 'Test error')
      end
    end
  end

  describe 'private methods' do
    let(:args) { { system_action: true } }

    describe '#system_action?' do
      it 'returns true when system_action is true' do
        expect(subject.send(:system_action?, args)).to be true
      end

      it 'returns false when system_action is false' do
        expect(subject.send(:system_action?, { system_action: false })).to be false
      end

      it 'returns false when system_action is not present' do
        expect(subject.send(:system_action?, {})).to be false
      end
    end

    describe '#agent_already_assigned_in_group?' do
      context 'when responder is blank' do
        before do
          allow(ticket).to receive(:responder).and_return(nil)
        end

        it 'returns false' do
          expect(subject.send(:agent_already_assigned_in_group?, ticket)).to be false
        end
      end

      context 'when responder is present and in group' do
        before do
          allow(ticket).to receive(:responder).and_return(responder)
          allow(responder).to receive(:present?).and_return(true)
          allow(responder).to receive(:agent_groups).and_return(agent_groups)
          allow(agent_groups).to receive(:where).with(observer: false, group_id: 100).and_return(agent_groups)
          allow(agent_groups).to receive(:exists?).and_return(true)
        end

        it 'returns true' do
          expect(subject.send(:agent_already_assigned_in_group?, ticket)).to be true
        end
      end

      context 'when responder is present but not in group' do
        before do
          allow(ticket).to receive(:responder).and_return(responder)
          allow(responder).to receive(:present?).and_return(true)
          allow(responder).to receive(:agent_groups).and_return(agent_groups)
          allow(agent_groups).to receive(:where).with(observer: false, group_id: 100).and_return(agent_groups)
          allow(agent_groups).to receive(:exists?).and_return(false)
        end

        it 'returns false' do
          expect(subject.send(:agent_already_assigned_in_group?, ticket)).to be false
        end
      end
    end

    describe '#should_execute_ia_from_workflow?' do
      context 'when all conditions met' do
        before do
          allow(ticket).to receive(:responder).and_return(nil)
        end

        it 'returns true' do
          expect(subject.send(:should_execute_ia_from_workflow?, ticket)).to be true
        end
      end

      context 'when not a Helpdesk::Ticket' do
        before do
          allow(ticket).to receive(:is_a?).with(Helpdesk::Ticket).and_return(false)
        end

        it 'returns false' do
          expect(subject.send(:should_execute_ia_from_workflow?, ticket)).to be false
        end
      end

      context 'when group is nil' do
        before do
          allow(ticket).to receive(:group).and_return(nil)
        end

        it 'returns false' do
          expect(subject.send(:should_execute_ia_from_workflow?, ticket)).to be_falsey
        end
      end

      context 'when group IA is disabled' do
        before do
          allow(group).to receive(:intelligent_assignment_enabled?).and_return(false)
        end

        it 'returns false' do
          expect(subject.send(:should_execute_ia_from_workflow?, ticket)).to be false
        end
      end

      context 'when agent already assigned in group' do
        before do
          allow(ticket).to receive(:responder).and_return(responder)
          allow(responder).to receive(:present?).and_return(true)
          allow(responder).to receive(:agent_groups).and_return(agent_groups)
          allow(agent_groups).to receive(:where).with(observer: false, group_id: 100).and_return(agent_groups)
          allow(agent_groups).to receive(:exists?).and_return(true)
        end

        it 'returns false' do
          expect(subject.send(:should_execute_ia_from_workflow?, ticket)).to be false
        end
      end
    end

    describe '#build_user_context_options' do
      it 'returns correct options hash' do
        args = { system_action: true }
        options = subject.send(:build_user_context_options, args)

        expect(options).to eq({
          user_id: 999,
          user_privileges: '7',
          account_id: 123,
          account_domain: 'test.freshservice.com'
        })
      end
    end
  end
end
