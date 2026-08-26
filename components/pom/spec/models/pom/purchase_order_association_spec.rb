# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Pom::PurchaseOrderAssociation, type: :model do
  describe '#pom_association_changes' do
    let(:account) { instance_double(Account, itam_powered_from_device42?: true) }

    before do
      allow(association).to receive(:account).and_return(account)
      allow(association).to receive(:membership_operation).and_return(:attached)
    end

    context 'when part association' do
      let(:association) do
        described_class.new(
          module_id: described_class::MODULE_TYPES[:part],
          item_id: 12,
          id: 2
        )
      end

      it 'returns parts payload with item_id and type only' do
        result = association.pom_association_changes
        payload = result[:parts].fetch(:attached)
        expect(payload[:item_id]).to eq(12)
        expect(payload[:type]).to eq('Itam::Part')
      end
    end

    context 'when device association' do
      let(:association) do
        described_class.new(
          module_id: described_class::MODULE_TYPES[:device],
          item_id: 99,
          id: 3
        )
      end

      it 'returns devices payload with item_id and type only' do
        result = association.pom_association_changes
        payload = result[:devices].fetch(:attached)
        expect(payload[:item_id]).to eq(99)
        expect(payload[:type]).to eq('Itam::Device')
      end
    end
  end

  describe '#push_to_central_v2? (private)' do
    let(:purchase_order_association) { described_class.new(module_id: module_id) }

    context 'when module_id is archived' do
      let(:module_id) { described_class::ARCHIVED_MODULE_TYPES[:archived_device] }

      it 'returns false for archived device' do
        result = purchase_order_association.send(:push_to_central_v2?)
        expect(result).to be false
      end
    end

    context 'when module_id is not archived' do
      let(:module_id) { described_class::MODULE_TYPES[:device] }

      it 'calls super for active device type' do
        allow(purchase_order_association).to receive_message_chain(:class, :superclass, :instance_method, :bind, :call).and_return(true)
        result = purchase_order_association.send(:push_to_central_v2?)
        expect(result).not_to be_nil
      end
    end

    context 'when unsupported module type' do
      let(:association) do
        described_class.new(
          module_id: 999,
          item_id: 1,
          id: 1
        )
      end
      before do
        allow(association).to receive(:account).and_return(account)
      end
      it 'returns nil' do
        expect(association.pom_association_changes).to be_nil
      end
    end
  end

  describe '#archived_item_type? (private)' do
    let(:purchase_order_association) { described_class.new(module_id: module_id) }

    context 'with archived device type' do
      let(:module_id) { described_class::ARCHIVED_MODULE_TYPES[:archived_device] }

      it 'returns true' do
        result = purchase_order_association.send(:archived_item_type?)
        expect(result).to be true
      end
    end

    context 'with active module type' do
      let(:module_id) { described_class::MODULE_TYPES[:device] }

      it 'returns false' do
        result = purchase_order_association.send(:archived_item_type?)
        expect(result).to be false
      end
    end
  end
end
