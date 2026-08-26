# frozen_string_literal: true

require 'spec_helper'

RSpec.describe OutgoingEmailFailure, type: :model do
  setup :activate_authlogic

  let(:portal) { @account.main_portal }

  let(:failure) do
    described_class.new(
      account_id: @account.id,
      failable_type: 'Helpdesk::Ticket',
      failable_id: 12,
      email_type: 'agent_reply',
      email: 'agent@example.com',
      failure_reason: 'smtp_error'
    )
  end

  before do
    @account.make_current
    allow(@account).to receive(:er_system_events?).and_return(true)
    allow(Current).to receive(:wf_event_trigger_ids).and_return([1, 2])
    allow(Portal).to receive(:current).and_return(portal)
    allow(LoadBalancedSidekiqWorker).to receive(:enqueue)
    allow(failure).to receive(:system_trigger?).and_return(false)
  end

  describe '#update_model_changes' do
    it 'marks email_delivery_failed in model_changes' do
      failure.update_model_changes
      expect(failure.instance_variable_get(:@model_changes)).to include(email_delivery_failed: true)
    end
  end

  describe '#filter_events' do
    let(:workflow_ticket) do
      double(id: 12, class: double(name: 'Helpdesk::Ticket'))
    end

    before do
      allow(failure).to receive(:workflow_entity_for_ticket).and_return(workflow_ticket)
    end

    it 'builds the workflow payload with account and portal context' do
      failure.update_model_changes

      expect(failure.filter_events).to include(
        current_events: include(email_delivery_failed: true),
        mod_id: 12,
        mod_class: 'Helpdesk::Ticket',
        user_id: @account.system_user_from_cache.id,
        acts_as_tenant: true,
        account_id: @account.id,
        portal_id: portal.id,
        system_event: true
      )
    end

    it 'omits portal_id when Portal.current is nil' do
      allow(Portal).to receive(:current).and_return(nil)
      failure.update_model_changes

      expect(failure.filter_events[:portal_id]).to be_nil
    end
  end

  describe '#process_wf_after_create' do
    it 'enqueues workflow execution with filtered events when system events enabled', %w[61810758 61797513] do
      allow(failure).to receive(:workflow_entity_for_ticket).and_return(double(id: 12, class: double(name: 'Helpdesk::Ticket')))
      allow(failure).to receive(:filter_events).and_return({ current_events: { email_delivery_failed: true } })

      failure.process_wf_after_create

      expect(LoadBalancedSidekiqWorker).to have_received(:enqueue).with(Workflow::ProcessExecution, hash_including(:current_events))
    end

    it 'does nothing when system events are disabled' do
      allow(@account).to receive(:er_system_events?).and_return(false)
      expect(LoadBalancedSidekiqWorker).not_to receive(:enqueue)

      failure.process_wf_after_create
    end

    it 'does not enqueue when skip_workflow_enqueue is set' do
      failure.skip_workflow_enqueue = true
      expect(LoadBalancedSidekiqWorker).not_to receive(:enqueue)

      failure.process_wf_after_create
    end
  end

  describe '#can_process_wf_after_update?' do
    it 'always returns false' do
      expect(failure.can_process_wf_after_update?).to be(false)
    end
  end

  describe '#can_process_wf_after_destroy?' do
    it 'always returns false' do
      expect(failure.can_process_wf_after_destroy?).to be(false)
    end
  end
end
