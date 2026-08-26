# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Workflow::Callback::Processor::Approval do
  before_all do
    ActsAsTenant.current_tenant = @account
  end

  context 'Execute Workflow resumption' do
    it 'workflow execution succeeds without errors' do
      args = {
        acts_as_tenant: true,
        user_id: Account.current.users.first.id,
        account_id: Account.current.id,
        mod_type: 'Helpdesk::Ticket',
        entity_id: 1,
        wf_event_id: 1,
        wf_jid: SecureRandom.hex,
        approval_sets_resumption_status: 1,
        hidden_event_approval_set_ids: [1, 2]
      }
      proxy_instance = instance_double(Workflow::Callback::Executor::Approval)
      allow(proxy_instance).to receive(:resume_execution).and_return(nil)
      allow(Workflow::Callback::Executor::Approval).to receive(:new).and_return(proxy_instance)
      described_class.new.perform(args)
    end

    it 'workflow execution succeeds with errors' do
      args = {
        acts_as_tenant: true,
        user_id: Account.current.users.first.id,
        account_id: Account.current.id,
        mod_type: 'Helpdesk::Ticket',
        entity_id: 1,
        wf_event_id: 1,
        wf_jid: SecureRandom.hex,
        approval_sets_resumption_status: 1,
        hidden_event_approval_set_ids: [1, 2]
      }
      proxy_instance = instance_double(Workflow::Callback::Executor::Approval)
      allow(proxy_instance).to receive(:resume_execution).and_raise(StandardError.new('Something went wrong'))
      allow(Workflow::Callback::Executor::Approval).to receive(:new).and_return(proxy_instance)
      described_class.new.perform(args)
    end
  end
end
