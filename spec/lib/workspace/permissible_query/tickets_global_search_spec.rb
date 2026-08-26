# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Workspace::PermissibleQuery::TicketsGlobalSearch do
  let(:user) { add_new_user(@account) }
  let(:workspace_ids) { nil }
  subject { described_class.build(user, :manage_tickets, workspace_ids: workspace_ids) }

  describe '#build' do
    context 'when workspace_ids is nil' do
      let(:workspace_ids) { nil }
      let(:workspaces_groups_by_scope) { { 'all' => { ws: [1, 2, 3] } } }
      let(:expected_query) { "(-workspace_id:-1)" }

      it 'returns the accessible workspace_ids in query' do
        allow(user).to receive(:privileged_workspaces_groups_by_scope).and_return(workspaces_groups_by_scope)
        expect(subject.query).to eq(expected_query)
      end
    end

    context 'when workspace_ids is provided' do
      context 'when user has access to all workspace ids provided' do
        let(:workspace_ids) { [1, 2] }
        let(:workspaces_groups_by_scope) { { 'all' => { ws: workspace_ids } } }
        let(:expected_query) { "(-workspace_id:-1)" }

        it 'returns the provided workspace_ids in query' do
          allow(user).to receive(:privileged_workspaces_groups_by_scope).and_return(workspaces_groups_by_scope)
          expect(subject.query).to eq(expected_query)
        end
      end

      context 'when user does not have access to all workspace ids provided' do
        let(:workspace_ids) { [1, 2, 3] }
        let(:workspaces_groups_by_scope) { { 'all' => { ws: [0, 1] } } }
        let(:expected_query) { Search::Fql.new('workspace_id', [1]).parenthesize.query }

        it 'returns the accessible workspace_ids provided in query' do
          allow(user).to receive(:privileged_workspaces_groups_by_scope).and_return(workspaces_groups_by_scope)
          expect(subject.query).to eq(expected_query)
        end
      end

      context 'when user does not have access to any workspace ids provided' do
        let(:workspace_ids) { [1, 2, 3] }
        let(:workspaces_groups_by_scope) { { 'all' => { ws: [4] } } }
        let(:expected_query) { Search::Fql.new('workspace_id', [4]).parenthesize.query }

        it 'returns the accessible workspace_ids with provided workspace_ids in query' do
          allow(user).to receive(:privileged_workspaces_groups_by_scope).and_return(workspaces_groups_by_scope)
          expect(subject.query).to eq(expected_query)
        end
      end
    end
  end
end
