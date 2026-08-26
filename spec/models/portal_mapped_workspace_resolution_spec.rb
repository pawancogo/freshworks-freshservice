# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Portal, type: :model do
  describe 'portal default mapped workspace resolution (draft fallback for agents)' do
    subject(:portal) { described_class.new }

    let(:primary_workspace) do
      instance_double(Workspace, display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    end
    let(:account) do
      instance_double(Account, workspaces_from_cache_by_display_ids: {
        Workspace::PRIMARY_WORKSPACE_DISPLAY_ID => primary_workspace
      })
    end

    before do
      allow(portal).to receive(:account).and_return(account)
      allow(User).to receive(:current).and_return(nil)
    end

    def workspace_double(display_id:, state:, position:, it_like: false)
      instance_double(
        Workspace,
        display_id: display_id,
        state: state,
        position: position,
        non_global_it_like_template?: it_like
      )
    end

    def stub_current_user(user)
      allow(User).to receive(:current).and_return(user)
    end

    def stub_draft_scope(workspaces, accessible_ids:, result:)
      filtered = double('draft relation')
      ordered = double('ordered draft relation')

      allow(workspaces).to receive(:where)
        .with(state: Workspace::Constants::WORKSPACE_STATE[:draft], display_id: accessible_ids)
        .and_return(filtered)
      allow(filtered).to receive(:order_by).with('position').and_return(ordered)
      allow(ordered).to receive(:first).and_return(result)
    end

    def stub_active_scope(workspaces, result:)
      filtered = double('active relation')
      ordered = double('ordered active relation')

      allow(workspaces).to receive(:where)
        .with(state: Workspace::Constants::WORKSPACE_STATE[:active])
        .and_return(filtered)
      allow(filtered).to receive(:order_by).with('position').and_return(ordered)
      allow(ordered).to receive(:first).and_return(result)
    end

    describe '#first_mapped_draft_ws_for_agent' do
      let(:workspaces) { double('workspace association') }
      let(:draft_ws) do
        workspace_double(
          display_id: 101,
          state: Workspace::Constants::WORKSPACE_STATE[:draft],
          position: 3
        )
      end

      before do
        allow(portal).to receive(:workspaces).and_return(workspaces)
      end

      it 'returns the accessible mapped draft with the lowest position for an agent' do
        agent = instance_double(User, agent?: true, accessible_workspace_ids: [draft_ws.display_id])
        stub_current_user(agent)
        stub_draft_scope(workspaces, accessible_ids: [draft_ws.display_id], result: draft_ws)

        expect(portal.first_mapped_draft_ws_for_agent).to eq(draft_ws)
      end

      it 'returns nil for a requester' do
        stub_current_user(instance_double(User, agent?: false))

        expect(portal.first_mapped_draft_ws_for_agent).to be_nil
      end

      it 'returns nil when the agent has no accessible workspace matching mapped drafts' do
        agent = instance_double(User, agent?: true, accessible_workspace_ids: [])
        stub_current_user(agent)
        stub_draft_scope(workspaces, accessible_ids: [], result: nil)

        expect(portal.first_mapped_draft_ws_for_agent).to be_nil
      end

      it 'returns nil when User.current is nil' do
        expect(portal.first_mapped_draft_ws_for_agent).to be_nil
      end

      context 'when multiple draft workspaces are mapped' do
        let(:draft_lower) do
          workspace_double(
            display_id: 102,
            state: Workspace::Constants::WORKSPACE_STATE[:draft],
            position: 1
          )
        end
        let(:draft_higher) do
          workspace_double(
            display_id: 103,
            state: Workspace::Constants::WORKSPACE_STATE[:draft],
            position: 5
          )
        end

        it 'returns the lowest-position draft among those the agent can access' do
          accessible_ids = [draft_ws.display_id, draft_lower.display_id, draft_higher.display_id]
          agent = instance_double(User, agent?: true, accessible_workspace_ids: accessible_ids)
          stub_current_user(agent)
          stub_draft_scope(workspaces, accessible_ids: accessible_ids, result: draft_lower)

          expect(portal.first_mapped_draft_ws_for_agent).to eq(draft_lower)
        end

        it 'returns the lowest-position draft when the agent can access only a subset' do
          agent = instance_double(User, agent?: true, accessible_workspace_ids: [draft_higher.display_id])
          stub_current_user(agent)
          stub_draft_scope(workspaces, accessible_ids: [draft_higher.display_id], result: draft_higher)

          expect(portal.first_mapped_draft_ws_for_agent).to eq(draft_higher)
        end
      end
    end

    describe '#first_mapped_ws' do
      let(:workspaces) { double('workspace association') }

      before do
        allow(portal).to receive(:workspaces).and_return(workspaces)
        allow(portal).to receive(:primary_workspace_mapped?).and_return(false)
      end

      context 'when only draft workspaces are mapped' do
        let(:draft_first) do
          workspace_double(
            display_id: 201,
            state: Workspace::Constants::WORKSPACE_STATE[:draft],
            position: 1
          )
        end
        let(:draft_second) do
          workspace_double(
            display_id: 202,
            state: Workspace::Constants::WORKSPACE_STATE[:draft],
            position: 2
          )
        end

        it 'returns the first draft by position for an agent' do
          stub_active_scope(workspaces, result: nil)
          allow(portal).to receive(:first_mapped_draft_ws_for_agent).and_return(draft_first)

          expect(portal.first_mapped_ws).to eq(draft_first)
        end

        it 'returns nil for a requester' do
          stub_active_scope(workspaces, result: nil)
          allow(portal).to receive(:first_mapped_draft_ws_for_agent).and_return(nil)

          expect(portal.first_mapped_ws).to be_nil
        end

        it 'returns nil for an agent who cannot access any mapped draft' do
          stub_active_scope(workspaces, result: nil)
          allow(portal).to receive(:first_mapped_draft_ws_for_agent).and_return(nil)

          expect(portal.first_mapped_ws).to be_nil
        end
      end

      context 'when an active workspace is mapped' do
        let(:active_ws) do
          workspace_double(
            display_id: 203,
            state: Workspace::Constants::WORKSPACE_STATE[:active],
            position: 1
          )
        end

        it 'returns the active workspace even for a requester' do
          stub_active_scope(workspaces, result: active_ws)

          expect(portal.first_mapped_ws).to eq(active_ws)
        end
      end
    end

    describe '#first_mapped_draft_it_like_ws_for_agent' do
      let(:it_draft) do
        workspace_double(
          display_id: 301,
          state: Workspace::Constants::WORKSPACE_STATE[:draft],
          position: 2,
          it_like: true
        )
      end

      before do
        allow(portal).to receive(:workspaces).and_return([it_draft])
      end

      it 'returns the accessible mapped IT-like draft with the lowest position for an agent' do
        agent = instance_double(User, agent?: true, accessible_workspace_ids: [it_draft.display_id])
        stub_current_user(agent)

        expect(portal.first_mapped_draft_it_like_ws_for_agent).to eq(it_draft)
      end

      it 'returns nil for a requester' do
        stub_current_user(instance_double(User, agent?: false))

        expect(portal.first_mapped_draft_it_like_ws_for_agent).to be_nil
      end

      it 'returns nil when the agent has no accessible workspace matching mapped drafts' do
        agent = instance_double(User, agent?: true, accessible_workspace_ids: [])
        stub_current_user(agent)

        expect(portal.first_mapped_draft_it_like_ws_for_agent).to be_nil
      end

      it 'returns nil when User.current is nil' do
        expect(portal.first_mapped_draft_it_like_ws_for_agent).to be_nil
      end

      context 'when multiple IT-like drafts are mapped' do
        let(:it_draft_lower) do
          workspace_double(
            display_id: 302,
            state: Workspace::Constants::WORKSPACE_STATE[:draft],
            position: 1,
            it_like: true
          )
        end
        let(:it_draft_higher) do
          workspace_double(
            display_id: 303,
            state: Workspace::Constants::WORKSPACE_STATE[:draft],
            position: 5,
            it_like: true
          )
        end

        before do
          allow(portal).to receive(:workspaces).and_return([it_draft, it_draft_lower, it_draft_higher])
        end

        it 'returns the draft with the lowest position' do
          accessible_ids = [it_draft.display_id, it_draft_lower.display_id, it_draft_higher.display_id]
          agent = instance_double(User, agent?: true, accessible_workspace_ids: accessible_ids)
          stub_current_user(agent)

          expect(portal.first_mapped_draft_it_like_ws_for_agent).to eq(it_draft_lower)
        end
      end
    end

    describe '#first_mapped_it_like_ws' do
      before do
        allow(portal).to receive(:primary_workspace_mapped?).and_return(false)
      end

      context 'when primary workspace is mapped' do
        before do
          allow(portal).to receive(:primary_workspace_mapped?).and_return(true)
        end

        it 'returns the primary workspace from cache' do
          expect(portal.first_mapped_it_like_ws).to eq(primary_workspace)
        end
      end

      context 'when only IT-like draft workspaces are mapped' do
        let(:it_draft) do
          workspace_double(
            display_id: 401,
            state: Workspace::Constants::WORKSPACE_STATE[:draft],
            position: 2,
            it_like: true
          )
        end

        before do
          allow(portal).to receive(:workspaces).and_return([it_draft])
        end

        it 'returns the draft for an agent' do
          allow(portal).to receive(:first_mapped_draft_it_like_ws_for_agent).and_return(it_draft)

          expect(portal.first_mapped_it_like_ws).to eq(it_draft)
        end

        it 'returns nil for a requester' do
          allow(portal).to receive(:first_mapped_draft_it_like_ws_for_agent).and_return(nil)

          expect(portal.first_mapped_it_like_ws).to be_nil
        end

        it 'returns nil for an agent who cannot access the mapped draft' do
          allow(portal).to receive(:first_mapped_draft_it_like_ws_for_agent).and_return(nil)

          expect(portal.first_mapped_it_like_ws).to be_nil
        end
      end

      context 'when an IT-like active workspace is mapped' do
        let(:it_draft) do
          workspace_double(
            display_id: 402,
            state: Workspace::Constants::WORKSPACE_STATE[:draft],
            position: 3,
            it_like: true
          )
        end
        let(:it_active) do
          workspace_double(
            display_id: 403,
            state: Workspace::Constants::WORKSPACE_STATE[:active],
            position: 1,
            it_like: true
          )
        end

        before do
          allow(portal).to receive(:workspaces).and_return([it_draft, it_active])
        end

        it 'returns the active workspace even for a requester' do
          expect(portal.first_mapped_it_like_ws).to eq(it_active)
        end
      end
    end

    describe '#it_like_workspaces_count' do
      it 'counts only non-global IT-like template workspaces' do
        it_ws = workspace_double(
          display_id: 501,
          state: Workspace::Constants::WORKSPACE_STATE[:active],
          position: 1,
          it_like: true
        )
        hr_ws = workspace_double(
          display_id: 502,
          state: Workspace::Constants::WORKSPACE_STATE[:active],
          position: 2,
          it_like: false
        )
        allow(portal).to receive(:workspaces).and_return([it_ws, hr_ws])

        expect(portal.it_like_workspaces_count).to eq(1)
      end

      it 'returns 0 when no IT-like workspaces are mapped' do
        hr_ws = workspace_double(
          display_id: 503,
          state: Workspace::Constants::WORKSPACE_STATE[:active],
          position: 1,
          it_like: false
        )
        allow(portal).to receive(:workspaces).and_return([hr_ws])

        expect(portal.it_like_workspaces_count).to eq(0)
      end
    end

    describe '#first_mapped_ws_id' do
      it 'returns the display_id of the first mapped workspace' do
        workspace = workspace_double(
          display_id: 601,
          state: Workspace::Constants::WORKSPACE_STATE[:active],
          position: 1
        )
        allow(portal).to receive(:first_mapped_ws).and_return(workspace)

        expect(portal.first_mapped_ws_id).to eq(workspace.display_id)
      end

      it 'returns nil when no accessible workspace is mapped' do
        allow(portal).to receive(:first_mapped_ws).and_return(nil)

        expect(portal.first_mapped_ws_id).to be_nil
      end
    end

    describe '#only_one_ws_mapped?' do
      it 'returns true when exactly one non-global workspace is mapped' do
        allow(portal).to receive(:workspaces_count).and_return(1)
        allow(portal).to receive(:global_workspace_mapped?).and_return(false)
        allow(Workspace).to receive(:single_workspace_mode).and_return(false)

        expect(portal.only_one_ws_mapped?).to be true
      end

      it 'returns false when multiple workspaces are mapped' do
        allow(portal).to receive(:workspaces_count).and_return(2)
        allow(portal).to receive(:global_workspace_mapped?).and_return(false)
        allow(Workspace).to receive(:single_workspace_mode).and_return(false)

        expect(portal.only_one_ws_mapped?).to be false
      end

      it 'returns true when single_workspace_mode is true regardless of count' do
        allow(portal).to receive(:workspaces_count).and_return(2)
        allow(portal).to receive(:global_workspace_mapped?).and_return(false)
        allow(Workspace).to receive(:single_workspace_mode).and_return(true)

        expect(portal.only_one_ws_mapped?).to be true
      end

      it 'returns false when one workspace is mapped but global workspace is mapped' do
        allow(portal).to receive(:workspaces_count).and_return(1)
        allow(portal).to receive(:global_workspace_mapped?).and_return(true)
        allow(Workspace).to receive(:single_workspace_mode).and_return(false)

        expect(portal.only_one_ws_mapped?).to be false
      end
    end

    describe '#atleast_one_accessible_ws_mapped?' do
      it 'is false for a requester' do
        allow(portal).to receive(:first_mapped_ws).and_return(nil)

        expect(portal.atleast_one_accessible_ws_mapped?).to be(false)
      end

      it 'is true for an agent who can access a mapped draft' do
        allow(portal).to receive(:first_mapped_ws).and_return(double('workspace'))

        expect(portal.atleast_one_accessible_ws_mapped?).to be(true)
      end

      it 'is true for a requester' do
        allow(portal).to receive(:first_mapped_ws).and_return(double('workspace'))

        expect(portal.atleast_one_accessible_ws_mapped?).to be(true)
      end
    end

    describe '#atleast_one_accessible_it_like_ws_mapped?' do
      it 'is false for a requester' do
        allow(portal).to receive(:first_mapped_it_like_ws).and_return(nil)

        expect(portal.atleast_one_accessible_it_like_ws_mapped?).to be(false)
      end

      it 'is true for a requester' do
        allow(portal).to receive(:first_mapped_it_like_ws).and_return(double('workspace'))

        expect(portal.atleast_one_accessible_it_like_ws_mapped?).to be(true)
      end
    end
  end
end
