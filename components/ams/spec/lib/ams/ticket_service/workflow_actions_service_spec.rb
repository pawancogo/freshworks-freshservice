# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Ams::TicketService::WorkflowActionsService do
  include WorkspaceHelper
  include TicketHelper
  include Ams::TicketHelper

  let(:ticket) { create_ticket(source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:alerts]) }
  let(:workflow_actions) do
    {
      mstf01: { name: 'mstf_01', value: %w('1', '2'), setter: 'update_to_ms' },
      append___mstf01: { name: 'mstf_01', value: %w('1', '2'), setter: 'append_to_ms' },
      remove___mstf01: { name: 'mstf_01', value: %w('1', '2'), setter: 'remove_to_ms' },
      lf_bigint01: { name: 'lf_bigint_01', value: '1', setter: 'update_to_lf' }
    }
  end

  let(:invalid_actions) do
    {
      'invalid': { name: 'invalid', value: '1' }
    }
  end

  shared_examples 'a workflow action' do |action_key|
    it "calls the #{action_key} setter with the correct parameters" do
      action = workflow_actions[action_key]
      expect(ticket).to receive(:safe_send).with("#{action[:setter]}=", action)

      described_class.new(ticket: ticket, workflow_actions: workflow_actions.slice(action_key), workspace_id: ticket.workspace_id).call
    end
  end

  describe '#workflow_actions' do
    include_examples 'a workflow action', :mstf01
    include_examples 'a workflow action', :append___mstf01
    include_examples 'a workflow action', :remove___mstf01
    include_examples 'a workflow action', :lf_bigint01
  end

  it 'does not calls the invalid actions without the setter parameters' do
    action = invalid_actions[:invalid]
    expect(ticket).not_to receive(:safe_send).with("#{action[:setter]}=", action)

    described_class.new(ticket: ticket, workflow_actions: invalid_actions, workspace_id: ticket.workspace_id).call
  end
end
