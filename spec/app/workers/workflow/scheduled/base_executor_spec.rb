# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Workflow::Scheduled::BaseExecutor, type: :unit do
  let(:executor) { Workflow::Scheduled::TicketExecutor.new }
  let(:account) { instance_double(Account, er_wf_group_filter_fix?: flag_enabled) }
  let(:current_workspace) { double('Workspace') }
  let(:ticket_module_id) { Workflow::WF_MODULES_LIST[:ticket] }
  let(:workflow) { double('Workflow', module_id: ticket_module_id) }

  describe '#evaluate_on_list_count' do
    before do
      allow(Account).to receive(:current).and_return(account)
    end

    context 'when the group filter fix flag is enabled' do
      let(:flag_enabled) { true }

      it 'removes ordering before count' do
        base_relation = double('base_relation')
        filtered_relation = double('filtered_relation')
        joined_relation = double('joined_relation')
        reordered_relation = double('reordered_relation')

        expect(executor).to receive(:evaluate_on_list).with(current_workspace, workflow).and_return(base_relation)
        expect(base_relation).to receive(:where).with('helpdesk_tickets.status = 2').and_return(filtered_relation)
        expect(filtered_relation).to receive(:joins).with('INNER JOIN helpdesk_schema_less_tickets ON helpdesk_schema_less_tickets.id = helpdesk_tickets.id').and_return(joined_relation)
        expect(joined_relation).to receive(:reorder).with(nil).and_return(reordered_relation)
        expect(reordered_relation).to receive(:count).with('helpdesk_tickets.id').and_return(3)

        expect(
          executor.send(
            :evaluate_on_list_count,
            current_workspace,
            workflow,
            'helpdesk_tickets.status = 2',
            'INNER JOIN helpdesk_schema_less_tickets ON helpdesk_schema_less_tickets.id = helpdesk_tickets.id'
          )
        ).to eq(3)
      end

      it 'falls back to bare id when workflow is absent' do
        base_relation = double('base_relation')
        filtered_relation = double('filtered_relation')
        joined_relation = double('joined_relation')
        reordered_relation = double('reordered_relation')

        expect(executor).to receive(:evaluate_on_list).with(current_workspace, nil).and_return(base_relation)
        expect(base_relation).to receive(:where).with(nil).and_return(filtered_relation)
        expect(filtered_relation).to receive(:joins).with(nil).and_return(joined_relation)
        expect(joined_relation).to receive(:reorder).with(nil).and_return(reordered_relation)
        expect(reordered_relation).to receive(:count).with('id').and_return(0)

        expect(executor.send(:evaluate_on_list_count, current_workspace, nil)).to eq(0)
      end
    end

    context 'when the group filter fix flag is disabled' do
      let(:flag_enabled) { false }

      it 'uses the legacy count query' do
        base_relation = double('base_relation')
        filtered_relation = double('filtered_relation')
        joined_relation = double('joined_relation')

        expect(executor).to receive(:evaluate_on_list).with(current_workspace, workflow).and_return(base_relation)
        expect(base_relation).to receive(:where).with('helpdesk_tickets.status = 2').and_return(filtered_relation)
        expect(filtered_relation).to receive(:joins).with('INNER JOIN helpdesk_schema_less_tickets ON helpdesk_schema_less_tickets.id = helpdesk_tickets.id').and_return(joined_relation)
        expect(joined_relation).not_to receive(:reorder)
        expect(joined_relation).to receive(:count).with('id').and_return(2)

        expect(
          executor.send(
            :evaluate_on_list_count,
            current_workspace,
            workflow,
            'helpdesk_tickets.status = 2',
            'INNER JOIN helpdesk_schema_less_tickets ON helpdesk_schema_less_tickets.id = helpdesk_tickets.id'
          )
        ).to eq(2)
      end
    end

    context 'when there is no current account' do
      let(:flag_enabled) { false }

      before do
        allow(Account).to receive(:current).and_return(nil)
      end

      it 'uses the legacy count query' do
        base_relation = double('base_relation')
        filtered_relation = double('filtered_relation')
        joined_relation = double('joined_relation')

        expect(executor).to receive(:evaluate_on_list).with(current_workspace, workflow).and_return(base_relation)
        expect(base_relation).to receive(:where).with('helpdesk_tickets.status = 2').and_return(filtered_relation)
        expect(filtered_relation).to receive(:joins).with('INNER JOIN helpdesk_schema_less_tickets ON helpdesk_schema_less_tickets.id = helpdesk_tickets.id').and_return(joined_relation)
        expect(joined_relation).not_to receive(:reorder)
        expect(joined_relation).to receive(:count).with('id').and_return(2)

        expect(
          executor.send(
            :evaluate_on_list_count,
            current_workspace,
            workflow,
            'helpdesk_tickets.status = 2',
            'INNER JOIN helpdesk_schema_less_tickets ON helpdesk_schema_less_tickets.id = helpdesk_tickets.id'
          )
        ).to eq(2)
      end
    end
  end
end
