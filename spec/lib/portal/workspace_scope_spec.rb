# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Portal::WorkspaceScope, type: :model do
  let(:account) { Account.current }
  let(:portal) { account.main_portal }

  before do
    allow(Portal).to receive(:current_or_main).and_return(portal)
  end

  describe '.from_portal_workspaces_itsm' do
    subject { Helpdesk::Ticket.from_portal_workspaces_itsm }

    context 'when esm_multiple_portals_itsm? is disabled' do
      before do
        allow(account).to receive(:esm_multiple_portals_itsm?).and_return(false)
        allow(account).to receive(:msp_enabled?).and_return(false)
      end

      it 'does not filter by workspace_id' do
        expect(subject.where_values_hash.keys).not_to include('workspace_id')
      end
    end

    context 'when msp_enabled? is true' do
      before do
        allow(account).to receive(:esm_multiple_portals_itsm?).and_return(true)
        allow(account).to receive(:msp_enabled?).and_return(true)
      end

      it 'does not filter by workspace_id' do
        expect(subject.where_values_hash.keys).not_to include('workspace_id')
      end
    end

    context 'when all_workspaces_mapped? is true' do
      before do
        allow(account).to receive(:esm_multiple_portals_itsm?).and_return(true)
        allow(account).to receive(:msp_enabled?).and_return(false)
        allow(portal).to receive(:all_workspaces_mapped?).and_return(true)
      end

      it 'does not filter by workspace_id' do
        expect(subject.where_values_hash.keys).not_to include('workspace_id')
      end
    end

    context 'when portal has specific workspaces mapped' do
      let(:mapped_workspace_ids) { [1, 2] }

      before do
        allow(account).to receive(:esm_multiple_portals_itsm?).and_return(true)
        allow(account).to receive(:msp_enabled?).and_return(false)
        allow(portal).to receive(:all_workspaces_mapped?).and_return(false)
        allow(portal).to receive(:workspace_display_ids).and_return(mapped_workspace_ids)
      end

      it 'filters by portal workspace_display_ids' do
        expect(subject.where_values_hash['workspace_id']).to eq(mapped_workspace_ids)
      end
    end
  end

  describe '.from_portal_workspaces' do
    context 'when account mode is itsm' do
      let(:mapped_workspace_ids) { [1, 2] }

      before do
        allow(account).to receive(:mode).and_return('itsm')
        allow(account).to receive(:esm_multiple_portals_itsm?).and_return(true)
        allow(account).to receive(:msp_enabled?).and_return(false)
        allow(portal).to receive(:all_workspaces_mapped?).and_return(false)
        allow(portal).to receive(:workspace_display_ids).and_return(mapped_workspace_ids)
      end

      it 'delegates to from_portal_workspaces_itsm' do
        expect(Helpdesk::Ticket.from_portal_workspaces.to_sql)
          .to eq(Helpdesk::Ticket.from_portal_workspaces_itsm.to_sql)
      end
    end

    context 'when account mode is msp' do
      before do
        allow(account).to receive(:mode).and_return('msp')
      end

      it 'does not filter by workspace_id' do
        expect(Helpdesk::Ticket.from_portal_workspaces.where_values_hash.keys)
          .not_to include('workspace_id')
      end
    end
  end
end
