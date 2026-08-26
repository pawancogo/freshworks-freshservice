# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Policy::Policies::ReorderService, type: :model do
  let(:workspace) { double('Workspace', display_id: 1) }
  let(:active_scope) { double('ActiveScope') }

  let(:scoper) do
    s = double('Scoper')
    allow(s).to receive(:active).and_return(active_scope)
    s
  end

  let(:contract) do
    c = double('Contract')
    allow(c).to receive(:scoper).and_return(scoper)
    c
  end

  let(:reorder_list) { [{ id: 1, position: 1 }, { id: 2, position: 2 }] }
  let(:initial_items) { [{ id: 1, position: 2 }, { id: 2, position: 1 }] }
  let(:reordered_items) { [{ id: 1, position: 1 }, { id: 2, position: 2 }] }
  let(:params) do
    {
      reorderlist: reorder_list,
      initial_items_position: initial_items,
      reordered_items: reordered_items
    }
  end

  describe '#call' do
    it 'delegates to compare_and_reorder_with_reordered_items with active scope' do
      expect_any_instance_of(described_class).to receive(:compare_and_reorder_with_reordered_items)
        .with(reorder_list, initial_items, reordered_items, active_scope)

      service = described_class.new(params: params, contract: contract, workspace: workspace)
      service.call
    end

    it 'uses active scope for reordering' do
      allow_any_instance_of(described_class).to receive(:compare_and_reorder_with_reordered_items)

      expect(scoper).to receive(:active).and_return(active_scope)

      service = described_class.new(params: params, contract: contract, workspace: workspace)
      service.call
    end
  end
end
