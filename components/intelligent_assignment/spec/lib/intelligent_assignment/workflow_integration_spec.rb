# frozen_string_literal: true

require 'spec_helper'

RSpec.describe IntelligentAssignment::WorkflowIntegration, type: :integration do
  # Create a test class that includes the module
  let(:test_class) do
    Class.new do
      include IntelligentAssignment::WorkflowIntegration

      def initialize
      end
    end
  end

  let(:test_instance) { test_class.new }
  let(:account) { double('Account', id: 123, itsm_irp_group_trigger?: true, route_iq_enabled?: true) }
  let(:ticket) { double('Helpdesk::Ticket', id: 456, account_id: 123, saved_change_to_group_id?: false) }
  let(:group) { double('Group', intelligent_assignment_enabled?: true) }
  let(:user) { double('User', id: 789) }
  let(:workflow_event) { double('Workflow::WorkflowEvent', id: 999, webrequest_event?: false, orchestration_event?: false) }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(ticket).to receive(:is_a?).with(Helpdesk::Ticket).and_return(true)
  end

  describe '#ia_enabled_for_entity?' do
    context 'when all conditions are met' do
      it 'returns true for valid ticket with ERM flag and route_iq enabled' do
        expect(test_instance.ia_enabled_for_entity?(ticket)).to be true
      end
    end

    context 'when ERM flag is disabled' do
      before { allow(account).to receive(:itsm_irp_group_trigger?).and_return(false) }

      it 'returns false' do
        expect(test_instance.ia_enabled_for_entity?(ticket)).to be false
      end
    end

    context 'when route_iq is disabled' do
      before { allow(account).to receive(:route_iq_enabled?).and_return(false) }

      it 'returns false' do
        expect(test_instance.ia_enabled_for_entity?(ticket)).to be false
      end
    end

    context 'when evaluate_on is nil' do
      it 'returns false' do
        expect(test_instance.ia_enabled_for_entity?(nil)).to be_falsey
      end
    end

    context 'when evaluate_on is not a Helpdesk::Ticket' do
      let(:non_ticket) { double('SomeOtherModel') }

      before { allow(non_ticket).to receive(:is_a?).with(Helpdesk::Ticket).and_return(false) }

      it 'returns false' do
        expect(test_instance.ia_enabled_for_entity?(non_ticket)).to be false
      end
    end
  end

  describe '#web_or_orch_blocking_event?' do
    before do
      allow(ticket).to receive(:web_orch_event).and_return(workflow_event)
    end

    context 'when event is web request' do
      before { allow(workflow_event).to receive(:webrequest_event?).and_return(true) }

      it 'returns true' do
        expect(test_instance.web_or_orch_blocking_event?(ticket)).to be true
      end
    end

    context 'when event is orchestration' do
      before { allow(workflow_event).to receive(:orchestration_event?).and_return(true) }

      it 'returns true' do
        expect(test_instance.web_or_orch_blocking_event?(ticket)).to be true
      end
    end

    context 'when event is timer (not web or orch)' do
      it 'returns false' do
        expect(test_instance.web_or_orch_blocking_event?(ticket)).to be false
      end
    end

    context 'when web_orch_event is nil' do
      before do
        allow(ticket).to receive(:web_orch_event).and_return(nil)
      end

      it 'returns false' do
        expect(test_instance.web_or_orch_blocking_event?(ticket)).to be false
      end
    end
  end

  describe '#store_ia_pending_in_redis' do
    let(:redis) { double('Redis') }
    let(:args) { { ia_trigger: true } }

    around do |example|
      original_redis_others = defined?($redis_others) ? $redis_others : nil
      $redis_others = redis
      example.run
    ensure
      $redis_others = original_redis_others
    end

    before do
      allow(ticket).to receive(:web_orch_event).and_return(workflow_event)
      allow(ticket).to receive(:account_id).and_return(123)
      allow(ticket).to receive(:id).and_return(456)
    end

    context 'when ia_trigger is present and event is web/orch' do
      before do
        allow(workflow_event).to receive(:webrequest_event?).and_return(true)
        allow(workflow_event).to receive(:orchestration_event?).and_return(false)
        allow(Current).to receive(:wf_locked).and_return(999)
      end

      it 'stores Redis key with 7 days expiry' do
        expect(redis).to receive(:setex).with('ia_pending:123:456:999', 604800, '1')
        test_instance.store_ia_pending_in_redis(args, ticket)
      end
    end

    context 'when event is not web/orch (timer or approval)' do
      before do
        allow(workflow_event).to receive(:webrequest_event?).and_return(false)
        allow(workflow_event).to receive(:orchestration_event?).and_return(false)
        allow(Current).to receive(:wf_locked).and_return(999)
      end

      it 'stores Redis even for timer/approval (user reverted specific check)' do
        expect(redis).to receive(:setex).with('ia_pending:123:456:999', 604800, '1')
        test_instance.store_ia_pending_in_redis(args, ticket)
      end
    end

    context 'when ia_trigger is not present and group not changed' do
      let(:args) { {} }

      before do
        allow(ticket).to receive(:saved_change_to_group_id?).and_return(false)
      end

      it 'does not store Redis' do
        expect(redis).not_to receive(:setex)
        test_instance.store_ia_pending_in_redis(args, ticket)
      end
    end

    context 'when Redis operation fails' do
      before do
        allow(workflow_event).to receive(:webrequest_event?).and_return(true)
        allow(workflow_event).to receive(:orchestration_event?).and_return(false)
        allow(workflow_event).to receive(:id).and_return(999)
        allow(Current).to receive(:wf_locked).and_return(nil)
        allow(redis).to receive(:setex).and_raise(StandardError.new('Redis error'))
      end

      it 'logs error and continues without raising' do
        expect(Rails.logger).to receive(:error).with(/Failed to store IA intent/)
        expect { test_instance.store_ia_pending_in_redis(args, ticket) }.not_to raise_error
      end
    end
  end

  describe '#enqueue_ia_worker_if_needed' do
    let(:args) { { ia_trigger: true } }
    let(:enqueuer) { double('Enqueuer', call: true) }

    before do
      allow(Workflow::IntelligentAssignmentEnqueuer).to receive(:new).and_return(enqueuer)
    end

    context 'when ia_trigger is present' do
      it 'enqueues IA worker' do
        expect(Workflow::IntelligentAssignmentEnqueuer).to receive(:new)
          .with(entity: ticket, user: user)
          .and_return(enqueuer)
        expect(enqueuer).to receive(:call)

        test_instance.enqueue_ia_worker_if_needed(args, ticket, user)
      end
    end

    context 'when group changed by workflow' do
      let(:args) { {} }

      before do
        allow(ticket).to receive(:saved_change_to_group_id?).and_return(true)
        allow(ticket).to receive(:group).and_return(group)
      end

      it 'enqueues IA worker' do
        expect(enqueuer).to receive(:call)
        test_instance.enqueue_ia_worker_if_needed(args, ticket, user)
      end
    end

    context 'when no trigger conditions met' do
      let(:args) { {} }

      before do
        allow(ticket).to receive(:saved_change_to_group_id?).and_return(false)
      end

      it 'does not enqueue IA worker' do
        expect(enqueuer).not_to receive(:call)
        test_instance.enqueue_ia_worker_if_needed(args, ticket, user)
      end
    end

    context 'when enqueue fails' do
      before do
        allow(enqueuer).to receive(:call).and_raise(StandardError.new('Enqueue error'))
      end

      it 'logs error and continues without raising' do
        expect(Rails.logger).to receive(:error).with(/Failed to enqueue IA worker/)
        expect { test_instance.enqueue_ia_worker_if_needed(args, ticket, user) }.not_to raise_error
      end
    end
  end

  describe '#enqueue_ia_after_resumption' do
    let(:wf_event_id) { 999 }
    let(:enqueuer) { double('Enqueuer', call: true) }

    before do
      allow(Workflow::IntelligentAssignmentEnqueuer).to receive(:new).and_return(enqueuer)
    end

    context 'when group changed during resumption' do
      before do
        allow(ticket).to receive(:saved_change_to_group_id?).and_return(true)
        allow(ticket).to receive(:group).and_return(group)
      end

      it 'enqueues IA worker' do
        expect(enqueuer).to receive(:call)
        test_instance.enqueue_ia_after_resumption(ticket, wf_event_id, user)
      end
    end

    context 'when Redis key exists for pending IA' do
      let(:redis) { double('Redis') }

      around do |example|
        original_redis_others = defined?($redis_others) ? $redis_others : nil
        $redis_others = redis
        example.run
      ensure
        $redis_others = original_redis_others
      end

      before do
        allow(ticket).to receive(:saved_change_to_group_id?).and_return(false)
        allow(ticket).to receive(:account_id).and_return(123)
        allow(ticket).to receive(:id).and_return(456)
        allow(redis).to receive(:get).with('ia_pending:123:456:999').and_return('1')
        allow(redis).to receive(:del)
      end

      it 'enqueues IA worker and clears Redis key' do
        expect(redis).to receive(:del).with('ia_pending:123:456:999')
        expect(enqueuer).to receive(:call)
        test_instance.enqueue_ia_after_resumption(ticket, wf_event_id, user)
      end
    end

    context 'when no conditions met' do
      let(:redis) { double('Redis') }

      around do |example|
        original_redis_others = defined?($redis_others) ? $redis_others : nil
        $redis_others = redis
        example.run
      ensure
        $redis_others = original_redis_others
      end

      before do
        allow(ticket).to receive(:saved_change_to_group_id?).and_return(false)
        allow(ticket).to receive(:account_id).and_return(123)
        allow(ticket).to receive(:id).and_return(456)
        allow(redis).to receive(:get).with('ia_pending:123:456:999').and_return(nil)
      end

      it 'does not enqueue IA worker' do
        expect(enqueuer).not_to receive(:call)
        test_instance.enqueue_ia_after_resumption(ticket, wf_event_id, user)
      end
    end

    context 'when wf_event_id is blank' do
      it 'does not enqueue IA worker' do
        expect(enqueuer).not_to receive(:call)
        test_instance.enqueue_ia_after_resumption(ticket, nil, user)
      end
    end

    context 'when enqueue fails after resumption' do
      before do
        allow(ticket).to receive(:saved_change_to_group_id?).and_return(true)
        allow(ticket).to receive(:group).and_return(group)
        allow(enqueuer).to receive(:call).and_raise(StandardError.new('Enqueue error'))
      end

      it 'logs error and continues without raising' do
        expect(Rails.logger).to receive(:error).with(/Failed to enqueue IA after resumption/)
        expect { test_instance.enqueue_ia_after_resumption(ticket, wf_event_id, user) }.not_to raise_error
      end
    end

    context 'when should_trigger_ia_after_resumption raises error' do
      before do
        allow(ticket).to receive(:saved_change_to_group_id?).and_raise(StandardError.new('Check error'))
      end

      it 'logs error and does not enqueue' do
        expect(Rails.logger).to receive(:error).with(/Error checking IA resumption/)
        expect(enqueuer).not_to receive(:call)
        test_instance.enqueue_ia_after_resumption(ticket, wf_event_id, user)
      end
    end
  end

  describe '#ia_trigger_present?' do
    context 'when ia_trigger is in args' do
      let(:args) { { ia_trigger: true } }

      it 'returns true' do
        expect(test_instance.send(:ia_trigger_present?, args, ticket)).to be true
      end
    end

    context 'when group changed by workflow' do
      let(:args) { {} }

      before do
        allow(ticket).to receive(:saved_change_to_group_id?).and_return(true)
        allow(ticket).to receive(:group).and_return(group)
      end

      it 'returns true' do
        expect(test_instance.send(:ia_trigger_present?, args, ticket)).to be true
      end
    end

    context 'when no trigger present' do
      let(:args) { {} }

      before do
        allow(ticket).to receive(:saved_change_to_group_id?).and_return(false)
      end

      it 'returns false' do
        expect(test_instance.send(:ia_trigger_present?, args, ticket)).to be false
      end
    end
  end

  describe '#group_changed_by_workflow?' do
    context 'when all conditions met' do
      before do
        allow(ticket).to receive(:saved_change_to_group_id?).and_return(true)
        allow(ticket).to receive(:group).and_return(group)
      end

      it 'returns true' do
        expect(test_instance.send(:group_changed_by_workflow?, ticket)).to be true
      end
    end

    context 'when group not changed' do
      before do
        allow(ticket).to receive(:saved_change_to_group_id?).and_return(false)
      end

      it 'returns false' do
        expect(test_instance.send(:group_changed_by_workflow?, ticket)).to be false
      end
    end

    context 'when group is nil' do
      before do
        allow(ticket).to receive(:saved_change_to_group_id?).and_return(true)
        allow(ticket).to receive(:group).and_return(nil)
      end

      it 'returns false' do
        expect(test_instance.send(:group_changed_by_workflow?, ticket)).to be_falsey
      end
    end

    context 'when group IA is disabled' do
      before do
        allow(ticket).to receive(:saved_change_to_group_id?).and_return(true)
        allow(ticket).to receive(:group).and_return(group)
        allow(group).to receive(:intelligent_assignment_enabled?).and_return(false)
      end

      it 'returns false' do
        expect(test_instance.send(:group_changed_by_workflow?, ticket)).to be false
      end
    end
  end

  describe '#check_and_clear_ia_pending' do
    let(:redis) { double('Redis') }
    let(:wf_event_id) { 999 }

    around do |example|
      original_redis_others = defined?($redis_others) ? $redis_others : nil
      $redis_others = redis
      example.run
    ensure
      $redis_others = original_redis_others
    end

    before do
      allow(ticket).to receive(:account_id).and_return(123)
      allow(ticket).to receive(:id).and_return(456)
    end

    context 'when Redis key exists' do
      before do
        allow(redis).to receive(:get).with('ia_pending:123:456:999').and_return('1')
        allow(redis).to receive(:del)
      end

      it 'returns true and deletes key' do
        expect(redis).to receive(:del).with('ia_pending:123:456:999')
        expect(test_instance.send(:check_and_clear_ia_pending, ticket, wf_event_id)).to be true
      end
    end

    context 'when Redis key does not exist' do
      before do
        allow(redis).to receive(:get).with('ia_pending:123:456:999').and_return(nil)
      end

      it 'returns false' do
        expect(redis).not_to receive(:del)
        expect(test_instance.send(:check_and_clear_ia_pending, ticket, wf_event_id)).to be false
      end
    end

    context 'when wf_event_id is blank' do
      it 'returns false without checking Redis' do
        expect(redis).not_to receive(:get)
        expect(test_instance.send(:check_and_clear_ia_pending, ticket, nil)).to be false
      end
    end

    context 'when Redis operation fails' do
      before do
        allow(redis).to receive(:get).and_raise(StandardError.new('Redis error'))
      end

      it 'logs error and returns false' do
        expect(Rails.logger).to receive(:error).with(/\[IA\] Redis error/)
        expect(test_instance.send(:check_and_clear_ia_pending, ticket, wf_event_id)).to be false
      end
    end
  end

  describe '#ia_pending_redis_key' do
    before do
      allow(ticket).to receive(:account_id).and_return(123)
      allow(ticket).to receive(:id).and_return(456)
    end

    context 'when wf_event_id is provided' do
      it 'returns key with provided event_id' do
        key = test_instance.send(:ia_pending_redis_key, ticket, 999)
        expect(key).to eq('ia_pending:123:456:999')
      end
    end

    context 'when wf_event_id is nil and Current.wf_locked exists' do
      before do
        allow(Current).to receive(:wf_locked).and_return('web_orch_event_888')
      end

      it 'returns key with Current.wf_locked' do
        key = test_instance.send(:ia_pending_redis_key, ticket, nil)
        expect(key).to eq('ia_pending:123:456:web_orch_event_888')
      end
    end
  end
end
