# frozen_string_literal: true

require "#{ROOT}/lib/workflow/intelligent_assignment_enqueuer"

RSpec.describe Workflow::IntelligentAssignmentEnqueuer, type: :unit do
  let(:entity) { double('Helpdesk::Ticket', display_id: 123, account_id: 456) }
  let(:user) { double('User', id: 789) }
  let(:group) { double('Group', intelligent_assignment_enabled?: true) }
  let(:responder) { double('Responder') }
  let(:agent_groups) { double('AgentGroups') }
  let(:worker) { class_double('Ticket::IntelligentAssignWorker') }

  subject { described_class.new(entity: entity, user: user) }

  before do
    stub_const('Helpdesk::Ticket', class_double('Helpdesk::Ticket'))
    stub_const('Ticket::IntelligentAssignWorker', worker) unless defined?(Ticket::IntelligentAssignWorker)
    allow(Ticket::IntelligentAssignWorker).to receive(:perform_async).and_return(true)
    allow(entity).to receive(:is_a?).with(Helpdesk::Ticket).and_return(true)
    allow(entity).to receive(:group).and_return(group)
    allow(entity).to receive(:group_id).and_return(100)
    allow(entity).to receive(:responder).and_return(nil)
    allow(entity).to receive(:oncall_ticket?).and_return(false)
    allow(nil).to receive(:blank?).and_return(true)
    allow(nil).to receive(:present?).and_return(false)
  end

  describe '#call' do
    context 'when all conditions are met' do
      it 'enqueues intelligent assignment worker' do
        expect(Ticket::IntelligentAssignWorker).to receive(:perform_async).with({
          ticket_id: 123,
          account_id: 456,
          acts_as_tenant: true,
          system_action: true
        })

        subject.call
      end
    end

    context 'when entity is not a ticket' do
      before do
        allow(entity).to receive(:is_a?).with(Helpdesk::Ticket).and_return(false)
      end

      it 'does not enqueue worker' do
        expect(Ticket::IntelligentAssignWorker).not_to receive(:perform_async)
        subject.call
      end
    end

    context 'when entity is oncall ticket' do
      before do
        allow(entity).to receive(:oncall_ticket?).and_return(true)
      end

      it 'does not enqueue worker' do
        expect(Ticket::IntelligentAssignWorker).not_to receive(:perform_async)
        subject.call
      end
    end

    context 'when group is nil' do
      before do
        allow(entity).to receive(:group).and_return(nil)
      end

      it 'does not enqueue worker' do
        expect(Ticket::IntelligentAssignWorker).not_to receive(:perform_async)
        subject.call
      end
    end

    context 'when intelligent assignment is disabled for group' do
      before do
        allow(group).to receive(:intelligent_assignment_enabled?).and_return(false)
      end

      it 'does not enqueue worker' do
        expect(Ticket::IntelligentAssignWorker).not_to receive(:perform_async)
        subject.call
      end
    end

    context 'when agent is already assigned in the group' do
      before do
        allow(entity).to receive(:responder).and_return(responder)
        allow(responder).to receive(:blank?).and_return(false)
        allow(responder).to receive(:present?).and_return(true)
        allow(responder).to receive(:agent_groups).and_return(agent_groups)
        allow(agent_groups).to receive(:where).with(observer: false, group_id: 100).and_return(agent_groups)
        allow(agent_groups).to receive(:exists?).and_return(true)
      end

      it 'does not enqueue worker' do
        expect(Ticket::IntelligentAssignWorker).not_to receive(:perform_async)
        subject.call
      end
    end

    context 'when responder is present but not in the group' do
      before do
        allow(entity).to receive(:responder).and_return(responder)
        allow(responder).to receive(:blank?).and_return(false)
        allow(responder).to receive(:present?).and_return(true)
        allow(responder).to receive(:agent_groups).and_return(agent_groups)
        allow(agent_groups).to receive(:where).with(observer: false, group_id: 100).and_return(agent_groups)
        allow(agent_groups).to receive(:exists?).and_return(false)
      end

      it 'enqueues worker' do
        expect(Ticket::IntelligentAssignWorker).to receive(:perform_async).with({
          ticket_id: 123,
          account_id: 456,
          acts_as_tenant: true,
          system_action: true
        })

        subject.call
      end
    end
  end
end
