# frozen_string_literal: true

require 'spec_helper'

RSpec.describe WorkspaceStrategies::Helpers::Solution, type: :unit do
  before do
    allow(Account).to receive(:current).and_return(@account)
  end

  describe '.fetch(:portal_ids, folder)' do
    let(:all_portals_id) { ::Solution::Constants::ALL_PORTALS_VISIBILITY_IDENTIFIER }

    context 'when ITSM' do
      it 'returns all-portals visibility identifier when folder is nil' do
        expect(described_class.fetch(:portal_ids, nil, account_mode: 'itsm')).to eq(all_portals_id)
      end

      it 'returns all-portals visibility identifier when root uses non-specific portal access' do
        root = instance_double('Solution::Folder', specific_portals_access?: false)
        folder = instance_double('Solution::Folder', root: root)
        expect(described_class.fetch(:portal_ids, folder, account_mode: 'itsm')).to eq(all_portals_id)
      end

      it 'returns plucked portal ids when root uses specific portals access' do
        portal_accesses = instance_double('ActiveRecord::Relation')
        root = instance_double('Solution::Folder', specific_portals_access?: true, portal_accesses: portal_accesses)
        folder = instance_double('Solution::Folder', root: root)
        allow(portal_accesses).to receive(:pluck).with(:portal_id).and_return([3, 7])
        expect(described_class.fetch(:portal_ids, folder, account_mode: 'itsm')).to eq([3, 7])
      end
    end

    it 'returns nil when account_mode is MSP' do
      folder = instance_double('Solution::Folder')
      expect(described_class.fetch(:portal_ids, folder, account_mode: 'msp')).to be_nil
    end
  end

  describe '.fetch(:folders_permissible_fields)' do
    context 'when account mode is ITSM' do
      it 'omits portal_access_mode and portal_ids when esm_multiple_portals_itsm? is false' do
        allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(false)

        fields = described_class.fetch(:folders_permissible_fields, account_mode: 'itsm')

        expect(fields).not_to include(:portal_access_mode, :portal_ids, :applicable_to_workspace_ids)
      end

      it 'includes portal_access_mode and portal_ids when esm_multiple_portals_itsm? is true' do
        allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)

        fields = described_class.fetch(:folders_permissible_fields, account_mode: 'itsm')

        expect(fields).to include(:portal_access_mode, :portal_ids)
        expect(fields).not_to include(:applicable_to_workspace_ids)
      end
    end

    context 'when fetch is invoked with account_mode msp' do
      it 'never includes portal_access_mode or portal_ids' do
        fields = described_class.fetch(:folders_permissible_fields, account_mode: 'msp')

        expect(fields).not_to include(:portal_access_mode, :portal_ids)
        expect(fields).to include(:applicable_to_workspace_ids)
      end
    end
  end
end
