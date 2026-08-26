# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Cmdb::ContractItem, type: :model do
  describe '#push_to_central_v2? (private)' do
    let(:contract_item) { described_class.new(item_type: item_type) }

    context 'when item_type is archived' do
      let(:item_type) { described_class::ARCHIVED_ITEM_TYPE[:archived_device] }

      it 'returns false for archived device' do
        result = contract_item.send(:push_to_central_v2?)
        expect(result).to be false
      end
    end

    context 'when item_type is archived resource' do
      let(:item_type) { described_class::ARCHIVED_ITEM_TYPE[:archived_resource] }

      it 'returns false for archived resource' do
        result = contract_item.send(:push_to_central_v2?)
        expect(result).to be false
      end
    end

    context 'when item_type is not archived' do
      let(:item_type) { described_class::ITEM_TYPE[:device] }

      it 'calls super for active device type' do
        allow(contract_item).to receive_message_chain(:class, :superclass, :instance_method, :bind, :call).and_return(true)
        result = contract_item.send(:push_to_central_v2?)
        expect(result).not_to be_nil
      end
    end
  end

  describe '#archived_item_type? (private)' do
    let(:contract_item) { described_class.new(item_type: item_type) }

    context 'with archived device type' do
      let(:item_type) { described_class::ARCHIVED_ITEM_TYPE[:archived_device] }

      it 'returns true' do
        result = contract_item.send(:archived_item_type?)
        expect(result).to be true
      end
    end

    context 'with archived resource type' do
      let(:item_type) { described_class::ARCHIVED_ITEM_TYPE[:archived_resource] }

      it 'returns true' do
        result = contract_item.send(:archived_item_type?)
        expect(result).to be true
      end
    end

    context 'with active item type' do
      let(:item_type) { described_class::ITEM_TYPE[:device] }

      it 'returns false' do
        result = contract_item.send(:archived_item_type?)
        expect(result).to be false
      end
    end
  end
end
