# frozen_string_literal: true
require 'rails_helper'

RSpec.describe ExportHelper, type: :helper do
  describe '.update_query_for_workspace_scope' do
    let(:query) { Account.current.all_contacts }
    let(:data_hash_with_active_state) do
      [{ 'condition' => 'workspace_state', 'value' => Workspace::ACTIVE_STATE }, { 'condition' => 'workspace_ids', 'value' => [] }]
    end
    let(:data_hash_without_active_state) do
      [{ 'condition' => 'workspace_state', 'value' => 'custom' }, { 'condition' => 'workspace_ids', 'value' => [1, 2] }]
    end
    let(:association) { :workspaces }

    context 'when account mode is ITSM' do
      before do
        allow(query).to receive(:joins).with(:workspaces).and_return(query)
        allow(query).to receive(:where).and_return(query)
      end

      it 'updates query for active workspace state' do
        described_class.update_query_for_workspace_scope(query, data_hash_with_active_state, association)
        expect(query).to have_received(:joins).with(:workspaces)
      end

      it 'updates query for specific workspace IDs' do
        described_class.update_query_for_workspace_scope(query, data_hash_without_active_state, association)
        expect(query).to have_received(:joins).with(:workspaces)
        expect(query).to have_received(:where).with('workspaces.display_id IN (?)', [1, 2])
      end

      it 'returns the query unchanged if no workspace conditions are present' do
        data_hash_without_active_state.clear
        result = described_class.update_query_for_workspace_scope(query, data_hash_without_active_state, association)
        expect(result).to eq(query)
        expect(query).not_to have_received(:joins)
        expect(query).not_to have_received(:where)
      end
    end

    context 'when account mode is MSP', account_mode: :msp do
      it 'return query with workspace users association and contacts without archived state if no workspace conditions are present' do
        data_hash_without_active_state.clear
        result = described_class.update_query_for_workspace_scope(query, data_hash_without_active_state, :member_workspaces)
        expect(result.to_sql).to include('NOT (workspaces.state = \'2\')')
      end
    end
  end
end
