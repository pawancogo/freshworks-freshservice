# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Va::ItsmPortalChoicePairs, type: :unit do
  describe '.pluck_pairs' do
    let(:portals_relation) { double('Portals::ActiveRecord_Relation') }
    let(:filtered_relation) { double('Portals::FilteredRelation') }
    let(:portal_ids) { [10, 20] }
    let(:itsm_multi_portal) { false }
    let(:global_workspace) { false }

    let(:account) do
      double(
        'Account',
        multiple_portals_itsm_enabled?: itsm_multi_portal,
        portals: portals_relation
      )
    end

    let(:workspace) do
      double(
        'Workspace',
        global_workspace?: global_workspace,
        portal_ids_with_global_mapping: portal_ids
      )
    end

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(Workspace).to receive(:current).and_return(workspace)
    end

    context 'when multiple_portals_itsm_enabled? is true and workspace is not global' do
      let(:itsm_multi_portal) { true }
      let(:global_workspace) { false }
      let(:rows) { [[10, 'Portal A'], [20, 'Portal B']] }

      it 'plucks id and name only for workspace portal ids (including global mapping)' do
        expect(portals_relation).to receive(:where).with(id: portal_ids).and_return(filtered_relation)
        expect(filtered_relation).to receive(:pluck).with(:id, :name).and_return(rows)

        expect(described_class.pluck_pairs).to eq(rows)
      end
    end

    context 'when multiple_portals_itsm_enabled? is false' do
      let(:itsm_multi_portal) { false }
      let(:global_workspace) { false }
      let(:rows) { [[1, 'Main'], [2, 'Other']] }

      it 'plucks id and name for all account portals' do
        expect(portals_relation).not_to receive(:where)
        expect(portals_relation).to receive(:pluck).with(:id, :name).and_return(rows)

        expect(described_class.pluck_pairs).to eq(rows)
      end
    end

    context 'when workspace is global' do
      let(:itsm_multi_portal) { true }
      let(:global_workspace) { true }
      let(:rows) { [[1, 'Global view']] }

      it 'plucks id and name for all account portals' do
        expect(portals_relation).not_to receive(:where)
        expect(portals_relation).to receive(:pluck).with(:id, :name).and_return(rows)

        expect(described_class.pluck_pairs).to eq(rows)
      end
    end
  end
end
