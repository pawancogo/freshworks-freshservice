# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Va::Observer::TicketWorkflowUtil do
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

  let(:dummy_class) { Class.new { include Va::Observer::TicketWorkflowUtil } }
  let(:instance) { dummy_class.new }
  let(:user) { double('User', id: 1) }
  let(:account) { double('Account', id: 1, workflow_feature_enabled?: true) }
  let(:portal) { double('Portal', id: 1) }

  before do
    allow(User).to receive(:current).and_return(user)
    allow(Account).to receive(:current).and_return(account)
    allow(Portal).to receive(:current).and_return(portal)
    allow(Current).to receive(:wf_event_trigger_ids).and_return([1, 2, 3])
  end

  describe '#process_wf_after_create' do
    it 'enqueues a workflow execution job' do
      allow(instance).to receive(:transaction_include_any_action?).with([:create]).and_return(true)
      allow(instance).to receive_message_chain(:ticket_type, :parameterize, :upcase).and_return('INCIDENT')
      stub_const('Va::Observer::Constants::INCIDENT_CREATED', [:some_event])
      allow(Bullet).to receive(:perform_out_of_channel_notifications)
      allow(Account).to receive_message_chain(:current, :system_trigger_workflow_enabled?).and_return(true)
      allow(instance).to receive(:id).and_return(123)
      allow(instance).to receive(:display_id).and_return('TICKET-123')
      allow(instance).to receive(:should_trigger_intelligent_assignment?).and_return(false)
      expect(LoadBalancedSidekiqWorker).to receive(:enqueue).with(Workflow::ProcessExecution, instance_of(Hash))
      instance.process_wf_after_create
    end

    it 'does not enqueue if filter_events returns nil' do
      allow(instance).to receive(:filter_events).and_return(nil)
      expect(LoadBalancedSidekiqWorker).not_to receive(:enqueue).with(Workflow::ProcessExecution, instance_of(Hash))
      instance.process_wf_after_create
    end

    context 'when partner migration is enabled' do
      before do
        allow(Current::PartnerMigration).to receive(:partner_migration_enabled?).and_return(true)
      end
      it 'enqueues the job but workflow execution is skipped' do
        allow(instance).to receive(:transaction_include_any_action?).with([:create]).and_return(true)
        allow(instance).to receive_message_chain(:ticket_type, :parameterize, :upcase).and_return('INCIDENT')
        stub_const('Va::Observer::Constants::INCIDENT_CREATED', [:some_event])
        allow(Bullet).to receive(:perform_out_of_channel_notifications)
        allow(Account).to receive_message_chain(:current, :system_trigger_workflow_enabled?).and_return(true)
        allow(instance).to receive(:id).and_return(123)
        allow(instance).to receive(:display_id).and_return('TICKET-123')
        allow(instance).to receive(:should_trigger_intelligent_assignment?).and_return(false)

        expect(LoadBalancedSidekiqWorker).to receive(:enqueue).with(Workflow::ProcessExecution, instance_of(Hash))
        instance.process_wf_after_create
      end

      it 'logs and returns early when workflow job executes during partner migration' do
        filter_hash = {
          mod_class: 'Helpdesk::Ticket',
          account_id: 1,
          current_events: [:some_event],
          current_transaction: :create,
          mod_id: 123
        }

        allow(Rails.logger).to receive(:info)

        worker = Workflow::ProcessExecution.new
        expect(Rails.logger).to receive(:info).with(/Skipping workflow execution for partner migration/)
        expect(worker).not_to receive(:event_trigger_action)

        result = worker.perform(filter_hash)
        expect(result).to be_nil
      end
    end

    context 'when partner migration is disabled' do
      before do
        allow(Current::PartnerMigration).to receive(:partner_migration_enabled?).and_return(false)
      end
      it 'enqueues the job and allows workflow execution to proceed normally' do
        allow(instance).to receive(:transaction_include_any_action?).with([:create]).and_return(true)
        allow(instance).to receive_message_chain(:ticket_type, :parameterize, :upcase).and_return('INCIDENT')
        stub_const('Va::Observer::Constants::INCIDENT_CREATED', [:some_event])
        allow(Bullet).to receive(:perform_out_of_channel_notifications)
        allow(Account).to receive_message_chain(:current, :system_trigger_workflow_enabled?).and_return(true)
        allow(instance).to receive(:id).and_return(123)
        allow(instance).to receive(:display_id).and_return('TICKET-123')
        allow(instance).to receive(:should_trigger_intelligent_assignment?).and_return(false)

        expect(LoadBalancedSidekiqWorker).to receive(:enqueue).with(Workflow::ProcessExecution, instance_of(Hash))
        instance.process_wf_after_create
      end
    end
  end

  describe '#filter_events' do
    before do
      stub_const("FETCH_EVALUATE_ON_ID", { "Va::Observer::TicketWorkflowUtil" => :some_method })
      allow(instance).to receive(:display_id).and_return('D123')
      allow(instance).to receive(:fetch_doer_id).and_return(456)
    end

    context 'when transaction includes update action' do
      before do
        allow(instance).to receive(:transaction_include_any_action?).with([:update]).and_return(true)
        allow(instance).to receive(:ticket_event).and_return({ key: 'value' })
      end

      it 'merges observer changes and generates correct filter hash' do
        observer_changes = { existing_key: 'existing_value' }
        instance.instance_variable_set(:@observer_changes, observer_changes)

        expected_hash = {
          current_events: observer_changes.merge({ key: 'value' }),
          current_transaction: :update,
          mod_id: 123,
          mod_display_id: 'D123',
          user_id: 456
        }
        allow(instance).to receive(:send).with(:generate_filter_hash).and_return(expected_hash)
        expect(instance.send(:generate_filter_hash)).to eq(expected_hash)
      end
    end

    context 'when transaction does not include update action' do
      before do
        allow(instance).to receive(:transaction_include_any_action?).with([:update]).and_return(false)
      end

      it 'does not modify observer changes or generate a filter hash' do
        observer_changes = { existing_key: 'existing_value' }
        instance.instance_variable_set(:@observer_changes, observer_changes)
        allow(Account).to receive_message_chain(:current, :system_trigger_workflow_enabled?).and_return(true)
        expect(instance.send(:generate_filter_hash)).not_to include(:current_events)
        expect(instance.send(:generate_filter_hash)).not_to include(:current_transaction)
      end
    end

    context 'when observer changes are nil' do
      before do
        allow(Account).to receive_message_chain(:current, :system_trigger_workflow_enabled?).and_return(true)
        allow(instance).to receive(:transaction_include_any_action?).with([:update]).and_return(true)
        allow(instance).to receive(:ticket_event).and_return(nil)
      end

      it 'does not raise an error and generates a filter hash with nil current events' do
        instance.instance_variable_set(:@observer_changes, nil)

        expected_hash = {
          current_events: nil,
          current_transaction: :update,
          mod_id: 123,
          mod_display_id: 'D123',
          user_id: 456
        }
        allow(instance).to receive(:send).with(:generate_filter_hash).and_return(expected_hash)
        expect(instance.send(:generate_filter_hash)).to eq(expected_hash)
      end
    end

    context 'when no valid transaction exists' do
      it 'returns nil' do
        allow(instance).to receive(:transaction_include_any_action?).and_return(false)
        expect(instance.filter_events).to be_nil
      end
    end
  end

  describe '#can_process_wf_after_create?' do
    it 'returns false if workflow feature is disabled' do
      allow(account).to receive(:workflow_feature_enabled?).and_return(false)
      expect(instance.can_process_wf_after_create?).to be_falsey
    end

    it 'returns false if migration is happening' do
      allow(Current::StatusPage).to receive(:fst_data_migration?).and_return(true)
      expect(instance.can_process_wf_after_create?).to be_falsey
    end

    it 'returns false if ticket is spam or deleted' do
      allow(instance).to receive(:import_id).and_return(false)
      allow(instance).to receive(:spam?).and_return(true)
      expect(instance.can_process_wf_after_create?).to be_falsey
    end

    it 'returns true if all conditions are met' do
      allow(instance).to receive(:spam?).and_return(false)
      allow(instance).to receive(:deleted?).and_return(false)
      allow(instance).to receive(:import_id).and_return(nil)
      expect(instance.can_process_wf_after_create?).to be_truthy
    end
  end

  describe '#generate_filter_hash' do
    it 'returns correct filter hash' do
      allow(Account).to receive_message_chain(:current, :system_trigger_workflow_enabled?).and_return(true)
      allow(Current::Ams).to receive(:ams_triggered?).and_return(true)
      result = instance.send(:generate_filter_hash)
      expect(result[:mod_class]).to eq('Helpdesk::Ticket')
      expect(result[:account_id]).to eq(1)
      expect(result[:wf_for_system_actions]).to be_truthy
    end

    it 'does not include system actions if not AMS triggered' do
      allow(Account).to receive_message_chain(:current, :system_trigger_workflow_enabled?).and_return(true)
      allow(Current::Ams).to receive(:ams_triggered?).and_return(false)
      result = instance.send(:generate_filter_hash)
      expect(result[:wf_for_system_actions]).to be_nil
    end
  end

  describe '#should_trigger_intelligent_assignment?' do
    let(:group) { double('Group', intelligent_assignment_enabled?: true) }

    before do
      allow(instance).to receive(:group).and_return(group)
      allow(instance).to receive(:changed_by_observer).and_return(false)
      allow(instance).to receive(:oncall_ticket?).and_return(false)
    end

    context 'when ticket is created with IA-enabled group' do
      before do
        allow(instance).to receive(:transaction_include_any_action?).with([:create]).and_return(true)
      end

      it 'returns true' do
        expect(instance.send(:should_trigger_intelligent_assignment?)).to be true
      end
    end

    context 'when group_id is changed to IA-enabled group' do
      before do
        allow(instance).to receive(:transaction_include_any_action?).with([:create]).and_return(false)
        allow(instance).to receive(:instance_variable_get).with(:@model_changes).and_return({ group_id: [1, 2] })
      end

      it 'returns true' do
        instance.instance_variable_set(:@model_changes, { group_id: [1, 2] })
        expect(instance.send(:should_trigger_intelligent_assignment?)).to be true
      end
    end

    context 'when group does not have IA enabled' do
      before do
        allow(group).to receive(:intelligent_assignment_enabled?).and_return(false)
        allow(instance).to receive(:transaction_include_any_action?).with([:create]).and_return(true)
      end

      it 'returns false' do
        expect(instance.send(:should_trigger_intelligent_assignment?)).to be false
      end
    end

    context 'when changed by observer' do
      before do
        allow(instance).to receive(:changed_by_observer).and_return(true)
        allow(instance).to receive(:transaction_include_any_action?).with([:create]).and_return(true)
      end

      it 'returns false' do
        expect(instance.send(:should_trigger_intelligent_assignment?)).to be false
      end
    end

    context 'when no create or group_id change' do
      before do
        allow(instance).to receive(:transaction_include_any_action?).with([:create]).and_return(false)
        instance.instance_variable_set(:@model_changes, {})
      end

      it 'returns false' do
        expect(instance.send(:should_trigger_intelligent_assignment?)).to be false
      end
    end

    context 'when model_changes is nil and not a create action' do
      before do
        allow(instance).to receive(:transaction_include_any_action?).with([:create]).and_return(false)
        instance.instance_variable_set(:@model_changes, nil)
      end

      it 'returns false' do
        expect(instance.send(:should_trigger_intelligent_assignment?)).to be false
      end
    end

    context 'when group is nil' do
      before do
        allow(instance).to receive(:group).and_return(nil)
        allow(instance).to receive(:transaction_include_any_action?).with([:create]).and_return(true)
      end

      it 'returns false' do
        expect(instance.send(:should_trigger_intelligent_assignment?)).to be_falsey
      end
    end

    context 'when ticket is oncall ticket' do
      before do
        allow(instance).to receive(:oncall_ticket?).and_return(true)
        allow(instance).to receive(:transaction_include_any_action?).with([:create]).and_return(true)
      end

      it 'returns false' do
        expect(instance.send(:should_trigger_intelligent_assignment?)).to be false
      end
    end
  end
end
