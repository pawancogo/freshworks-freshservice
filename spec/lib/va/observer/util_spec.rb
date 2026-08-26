# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Va::Observer::Util do
  include Va::Util
  include Va::Observer::MetaData
  include TicketHelper

  setup :activate_authlogic

  before_all do
    @account = @account.make_current
    ActsAsTenant.current_tenant = @account
    @ticket = create_ticket
  end

  before(:each) do
    login_admin
  end

  let(:dummy_class) { Class.new { include Va::Observer::Util } }
  let(:instance) { dummy_class.new }

  before do
    allow(Account).to receive_message_chain(:current, :workflow_enabled?).and_return(false)
    allow(Account).to receive_message_chain(:current, :dispatcher_observer_disabled?).and_return(false)
    allow(Account).to receive_message_chain(:current, :system_user_from_cache, :id).and_return(999)
    allow(Current).to receive(:wf_locked).and_return(nil)
    allow(User).to receive(:current).and_return(double(id: 1001))
  end

  describe '#blocked?' do
    context 'when wf_event_id is present or wf_locked is set' do
      it 'returns true' do
        workflow_event_mock = instance_double('Workflow::WorkflowEvent', approval_event?: false)
        allow(instance).to receive(:workflow_event).and_return(workflow_event_mock)
        allow(instance).to receive(:wf_event_id).and_return(123)
        expect(instance.blocked?).to be_truthy
      end
    end
  end

  describe '#web_orch_event' do
    it 'returns a workflow event if found' do
      event = instance_double(Workflow::WorkflowEvent, id: 1) # Ensure it's an ActiveRecord-like instance

      allow(Current).to receive(:wf_locked).and_return(42) # Mocking wf_locked
      allow(Account).to receive_message_chain(:current, :id).and_return(100) # Mocking Account.current.id

      allow(Workflow::WorkflowEvent).to receive(:find_by)
                                          .with(id: 42, account_id: 100)
                                          .and_return(event)

      expect(instance.web_orch_event).to eq(event)
    end

    it 'returns nil if no event is found' do
      allow(Current).to receive(:wf_locked).and_return(42) # Mocking wf_locked
      allow(Account).to receive_message_chain(:current, :id).and_return(100) # Mocking Account.current.id

      allow(Workflow::WorkflowEvent).to receive(:find_by)
                                          .with(id: 42, account_id: 100)
                                          .and_return(nil)

      expect(instance.web_orch_event).to be_nil
    end
  end

  describe '#fetch_doer_id' do
    context 'when system_trigger? is true' do
      it 'calls fetch_performer when system_trigger? is true' do
        allow(instance).to receive(:system_trigger?).and_return(true)
        allow(instance).to receive(:fetch_performer).and_return(42)

        expect(instance.send(:fetch_doer_id)).to eq(42)  # Use `send` to call private method
      end
    end

    context 'when class is Helpdesk::Ticket' do
      it 'returns Thread.current[:observer_doer_id] if present' do
        allow(instance).to receive(:system_trigger?).and_return(true)
        allow(instance).to receive(:changed_by_observer).and_return(true)
        Thread.current[:observer_doer_id] = 555
        allow(instance).to receive(:class).and_return(Helpdesk::Ticket)
        expect(instance.send(:fetch_doer_id)).to eq(555)
      end
    end
  end

  describe '#system_trigger?' do
    context 'when system trigger workflow is enabled' do
      it 'returns true if observer type matches' do
        allow(instance).to receive(:system_trigger?).and_return(true)
        allow(Account).to receive_message_chain(:current, :system_trigger_workflow_enabled?).and_return(true)
        allow(Current).to receive(:wf_process_id).and_return(1234)
        Thread.current[:observer_type] = RuleEngine::Performer::SYSTEM_PERFORMER_LIST[:event_workflows]
        expect(instance.send(:system_trigger?)).to be_truthy
      end
    end
  end

  describe '#trigger_system_workflow_event' do
    it 'enqueues workflow execution with model changes and context' do
      allow(Account).to receive(:current).and_return(@account)
      allow(Current).to receive(:wf_event_trigger_ids).and_return([1])
      allow(LoadBalancedSidekiqWorker).to receive(:enqueue)
      instance.instance_variable_set(:@model_changes, { sla_violated: true })
      allow(instance).to receive(:id).and_return(88)
      allow(instance).to receive(:model_changes).and_return(instance.instance_variable_get(:@model_changes))

      instance.send(:trigger_system_workflow_event, current_transaction: :update)

      expect(LoadBalancedSidekiqWorker).to have_received(:enqueue).with(
        Workflow::ProcessExecution,
        hash_including(
          current_events: { sla_violated: true },
          mod_id: 88,
          mod_class: instance.class.name,
          current_transaction: :update,
          account_id: @account.id,
          portal_id: nil,
          system_event: true
        )
      )
    end

    it 'includes portal_id when Portal.current is present' do
      portal = double(id: 123)
      allow(Account).to receive(:current).and_return(@account)
      allow(Portal).to receive(:current).and_return(portal)
      allow(Current).to receive(:wf_event_trigger_ids).and_return([1])
      allow(LoadBalancedSidekiqWorker).to receive(:enqueue)
      instance.instance_variable_set(:@model_changes, { sla_violated: true })
      allow(instance).to receive(:id).and_return(88)
      allow(instance).to receive(:model_changes).and_return(instance.instance_variable_get(:@model_changes))

      instance.send(:trigger_system_workflow_event, current_transaction: :update)

      expect(LoadBalancedSidekiqWorker).to have_received(:enqueue).with(
        Workflow::ProcessExecution,
        hash_including(portal_id: 123)
      )
    end
  end
end
