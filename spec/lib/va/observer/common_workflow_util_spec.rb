# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Va::Observer::CommonWorkflowUtil do
  let(:dummy_class) { Class.new { include Va::Observer::CommonWorkflowUtil } }
  let(:instance) { dummy_class.new }

  describe '#transaction_action' do
    context 'when transaction includes create action' do
      before do
        allow(instance).to receive(:transaction_include_any_action?).with([:create]).and_return(true)
        allow(instance).to receive(:transaction_include_any_action?).with([:update]).and_return(false)
      end

      it 'returns :create' do
        expect(instance.transaction_action).to eq(:create)
      end
    end

    context 'when transaction includes update action but not create' do
      before do
        allow(instance).to receive(:transaction_include_any_action?).with([:create]).and_return(false)
        allow(instance).to receive(:transaction_include_any_action?).with([:update]).and_return(true)
      end

      it 'returns :update' do
        expect(instance.transaction_action).to eq(:update)
      end
    end

    context 'when transaction includes both create and update actions' do
      before do
        allow(instance).to receive(:transaction_include_any_action?).with([:create]).and_return(true)
        allow(instance).to receive(:transaction_include_any_action?).with([:update]).and_return(true)
      end

      it 'returns :create (first condition takes precedence)' do
        expect(instance.transaction_action).to eq(:create)
      end
    end

    context 'when transaction includes neither create nor update actions' do
      before do
        allow(instance).to receive(:transaction_include_any_action?).with([:create]).and_return(false)
        allow(instance).to receive(:transaction_include_any_action?).with([:update]).and_return(false)
      end

      it 'returns nil' do
        expect(instance.transaction_action).to be_nil
      end
    end
  end

  describe '#enqueue_ticket_worker' do
    let(:events_params) { { ticket_action: :create } }
    let(:evaluate_on_id) { 123 }
    let(:doer_id) { 456 }
    let(:mod_class) { 'Helpdesk::Ticket' }

    before do
      allow(Account).to receive(:current).and_return(@account)
      allow(Portal).to receive(:current).and_return(double(id: 1))
      allow(Current).to receive(:wf_event_trigger_ids).and_return([])
      allow(instance).to receive(:system_trigger?).and_return(false)
      allow(LoadBalancedSidekiqWorker).to receive(:enqueue)
    end

    context 'when er_wf_loop_fix flag is enabled' do
      before do
        allow(@account).to receive(:er_wf_loop_fix?).and_return(true)
      end

      context 'with create transaction' do
        before do
          allow(instance).to receive(:transaction_action).and_return(:create)
        end

        it 'includes current_transaction in workflow parameters' do
          expected_params = {
            current_events: events_params,
            mod_id: evaluate_on_id,
            user_id: doer_id,
            mod_class: mod_class,
            acts_as_tenant: true,
            account_id: @account.id,
            portal_id: 1,
            wf_event_trigger_ids: [],
            system_trigger: false,
            current_transaction: :create
          }

          expect(LoadBalancedSidekiqWorker).to receive(:enqueue)
            .with(Workflow::ProcessExecution, expected_params)

          instance.enqueue_ticket_worker(events_params, evaluate_on_id, doer_id, mod_class)
        end
      end

      context 'with update transaction' do
        before do
          allow(instance).to receive(:transaction_action).and_return(:update)
        end

        it 'includes current_transaction in workflow parameters' do
          expected_params = {
            current_events: events_params,
            mod_id: evaluate_on_id,
            user_id: doer_id,
            mod_class: mod_class,
            acts_as_tenant: true,
            account_id: @account.id,
            portal_id: 1,
            wf_event_trigger_ids: [],
            system_trigger: false,
            current_transaction: :update
          }

          expect(LoadBalancedSidekiqWorker).to receive(:enqueue)
            .with(Workflow::ProcessExecution, expected_params)

          instance.enqueue_ticket_worker(events_params, evaluate_on_id, doer_id, mod_class)
        end
      end

      context 'with no transaction action' do
        before do
          allow(instance).to receive(:transaction_action).and_return(nil)
        end

        it 'includes current_transaction as nil in workflow parameters' do
          expected_params = {
            current_events: events_params,
            mod_id: evaluate_on_id,
            user_id: doer_id,
            mod_class: mod_class,
            acts_as_tenant: true,
            account_id: @account.id,
            portal_id: 1,
            wf_event_trigger_ids: [],
            system_trigger: false,
            current_transaction: nil
          }

          expect(LoadBalancedSidekiqWorker).to receive(:enqueue)
            .with(Workflow::ProcessExecution, expected_params)

          instance.enqueue_ticket_worker(events_params, evaluate_on_id, doer_id, mod_class)
        end
      end
    end

    context 'when er_wf_loop_fix flag is disabled' do
      before do
        allow(@account).to receive(:er_wf_loop_fix?).and_return(false)
        allow(instance).to receive(:transaction_action).and_return(:create)
      end

      it 'does not include current_transaction in workflow parameters' do
        expected_params = {
          current_events: events_params,
          mod_id: evaluate_on_id,
          user_id: doer_id,
          mod_class: mod_class,
          acts_as_tenant: true,
          account_id: @account.id,
          portal_id: 1,
          wf_event_trigger_ids: [],
          system_trigger: false
        }

        expect(LoadBalancedSidekiqWorker).to receive(:enqueue)
          .with(Workflow::ProcessExecution, expected_params)

        instance.enqueue_ticket_worker(events_params, evaluate_on_id, doer_id, mod_class)
      end

      it 'does not call transaction_action method when flag is off' do
        expect(instance).not_to receive(:transaction_action)
        instance.enqueue_ticket_worker(events_params, evaluate_on_id, doer_id, mod_class)
      end
    end

    context 'when events_params is blank' do
      it 'returns early without enqueueing' do
        expect(LoadBalancedSidekiqWorker).not_to receive(:enqueue)
        instance.enqueue_ticket_worker({}, evaluate_on_id, doer_id, mod_class)
      end
    end
  end

  describe '#enqueue_itil_workflow_job' do
    let(:itil_instance) do
      Class.new do
        include Va::Observer::CommonWorkflowUtil
        include Va::Observer::ItilObserverUtil

        def class
          OpenStruct.new(name: 'Itil::Change')
        end

        def change_id
          789
        end

        def system_trigger?
          false
        end

        def system_user_id
          nil
        end

        def find_module_name(class_name)
          'Change'
        end

        def send(method_name)
          case method_name
          when 'change_id'
            789
          else
            super
          end
        end

        def is_a?(klass)
          (klass == Cmdb::Request) ? @is_cmdb_request : false
        end

        def added_by_impacted_service_analyser?
          @added_by_impacted_service_analyser || false
        end

        def set_cmdb_request(value)
          @is_cmdb_request = value
        end

        def set_added_by_impacted_service_analyser(value)
          @added_by_impacted_service_analyser = value
        end
      end.new
    end

    let(:model_changes) { { status: [2, 3] } }

    before do
      allow(Account).to receive(:current).and_return(@account)
      allow(@account).to receive(:workflow_feature_enabled?).and_return(true)
      allow(Portal).to receive(:current).and_return(double(id: 1))
      allow(Current).to receive(:wf_event_trigger_ids).and_return([])
      allow(User).to receive(:current).and_return(double(id: 456))

      # Set thread variables directly instead of mocking
      Thread.current[:observer_doer_id] = nil

      allow(LoadBalancedSidekiqWorker).to receive(:enqueue)

      # Mock the ITIL_EVENTS constant
      stub_const('Va::Observer::Constants::ITIL_EVENTS', [:status])

      # Mock the EVENT_MODULE constant
      stub_const('Va::Observer::ItilObserverUtil::EVENT_MODULE', { Change: 'Change' })

      # Set up instance variables
      itil_instance.instance_variable_set(:@model_changes, model_changes)

      # Mock user_present? method
      allow(itil_instance).to receive(:user_present?).and_return(true)
    end

    after do
      # Clean up thread variables to avoid affecting other tests
      Thread.current[:observer_doer_id] = nil
    end

    context 'when er_wf_loop_fix flag is enabled' do
      before do
        allow(@account).to receive(:er_wf_loop_fix?).and_return(true)
      end

      context 'with create transaction' do
        before do
          allow(itil_instance).to receive(:transaction_action).and_return(:create)
        end

        it 'includes current_transaction in workflow parameters' do
          expected_params = {
            current_events: { status: [2, 3] },
            mod_id: 789,
            user_id: 456,
            mod_class: 'Itil::Change',
            acts_as_tenant: true,
            account_id: @account.id,
            portal_id: 1,
            wf_event_trigger_ids: [],
            system_trigger: false,
            current_transaction: :create,
            wf_for_system_actions: nil
          }

          expect(LoadBalancedSidekiqWorker).to receive(:enqueue)
            .with(Workflow::ProcessExecution, expected_params)

          itil_instance.enqueue_itil_workflow_job
        end
      end

      context 'with update transaction' do
        before do
          allow(itil_instance).to receive(:transaction_action).and_return(:update)
        end

        it 'includes current_transaction in workflow parameters' do
          expected_params = {
            current_events: { status: [2, 3] },
            mod_id: 789,
            user_id: 456,
            mod_class: 'Itil::Change',
            acts_as_tenant: true,
            account_id: @account.id,
            portal_id: 1,
            wf_event_trigger_ids: [],
            system_trigger: false,
            current_transaction: :update,
            wf_for_system_actions: nil
          }

          expect(LoadBalancedSidekiqWorker).to receive(:enqueue)
            .with(Workflow::ProcessExecution, expected_params)

          itil_instance.enqueue_itil_workflow_job
        end
      end

      context 'with nil transaction action' do
        before do
          allow(itil_instance).to receive(:transaction_action).and_return(nil)
        end

        it 'includes current_transaction as nil in workflow parameters' do
          expected_params = {
            current_events: { status: [2, 3] },
            mod_id: 789,
            user_id: 456,
            mod_class: 'Itil::Change',
            acts_as_tenant: true,
            account_id: @account.id,
            portal_id: 1,
            wf_event_trigger_ids: [],
            system_trigger: false,
            current_transaction: nil,
            wf_for_system_actions: nil
          }

          expect(LoadBalancedSidekiqWorker).to receive(:enqueue)
            .with(Workflow::ProcessExecution, expected_params)

          itil_instance.enqueue_itil_workflow_job
        end
      end

      context 'when instance is Cmdb::Request and added_by_impacted_service_analyser' do
        before do
          allow(itil_instance).to receive(:transaction_action).and_return(:create)
          itil_instance.set_cmdb_request(true)
          itil_instance.set_added_by_impacted_service_analyser(true)
        end

        it 'includes current_transaction and sets wf_for_system_actions to true' do
          expected_params = {
            current_events: { status: [2, 3] },
            mod_id: 789,
            user_id: 456,
            mod_class: 'Itil::Change',
            acts_as_tenant: true,
            account_id: @account.id,
            portal_id: 1,
            wf_event_trigger_ids: [],
            system_trigger: false,
            current_transaction: :create,
            wf_for_system_actions: true
          }

          expect(LoadBalancedSidekiqWorker).to receive(:enqueue)
            .with(Workflow::ProcessExecution, expected_params)

          itil_instance.enqueue_itil_workflow_job
        end
      end
    end

    context 'when er_wf_loop_fix flag is disabled' do
      before do
        allow(@account).to receive(:er_wf_loop_fix?).and_return(false)
        allow(itil_instance).to receive(:transaction_action).and_return(:create)
      end

      it 'does not include current_transaction in workflow parameters' do
        expected_params = {
          current_events: { status: [2, 3] },
          mod_id: 789,
          user_id: 456,
          mod_class: 'Itil::Change',
          acts_as_tenant: true,
          account_id: @account.id,
          portal_id: 1,
          wf_event_trigger_ids: [],
          system_trigger: false,
          wf_for_system_actions: nil
        }

        expect(LoadBalancedSidekiqWorker).to receive(:enqueue)
          .with(Workflow::ProcessExecution, expected_params)

        itil_instance.enqueue_itil_workflow_job
      end

      it 'does not call transaction_action method when flag is off' do
        expect(itil_instance).not_to receive(:transaction_action)
        itil_instance.enqueue_itil_workflow_job
      end

      context 'when instance is Cmdb::Request and added_by_impacted_service_analyser' do
        before do
          itil_instance.set_cmdb_request(true)
          itil_instance.set_added_by_impacted_service_analyser(true)
        end

        it 'does not include current_transaction but still sets wf_for_system_actions to true' do
          expected_params = {
            current_events: { status: [2, 3] },
            mod_id: 789,
            user_id: 456,
            mod_class: 'Itil::Change',
            acts_as_tenant: true,
            account_id: @account.id,
            portal_id: 1,
            wf_event_trigger_ids: [],
            system_trigger: false,
            wf_for_system_actions: true
          }

          expect(LoadBalancedSidekiqWorker).to receive(:enqueue)
            .with(Workflow::ProcessExecution, expected_params)

          itil_instance.enqueue_itil_workflow_job
        end
      end
    end

    context 'when prerequisites are not met' do
      it 'returns early when workflow feature is disabled' do
        allow(@account).to receive(:workflow_feature_enabled?).and_return(false)

        expect(LoadBalancedSidekiqWorker).not_to receive(:enqueue)
        expect(itil_instance).not_to receive(:transaction_action)

        itil_instance.enqueue_itil_workflow_job
      end

      it 'returns early when user is not present' do
        allow(itil_instance).to receive(:user_present?).and_return(false)

        expect(LoadBalancedSidekiqWorker).not_to receive(:enqueue)
        expect(itil_instance).not_to receive(:transaction_action)

        itil_instance.enqueue_itil_workflow_job
      end

      it 'returns early when model changes are blank' do
        itil_instance.instance_variable_set(:@model_changes, {})

        expect(LoadBalancedSidekiqWorker).not_to receive(:enqueue)
        expect(itil_instance).not_to receive(:transaction_action)

        itil_instance.enqueue_itil_workflow_job
      end
    end
  end
end
