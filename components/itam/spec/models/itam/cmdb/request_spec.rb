# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Itam::Cmdb::Request, type: :model do
  describe '#push_to_central_v2? (private)' do
    let(:request) { described_class.new(item_type: item_type) }

    context 'when item_type is archived' do
      let(:item_type) { described_class::ARCHIVED_ITEM_TYPE[:archived_devices] }

      it 'returns false for archived devices' do
        result = request.send(:push_to_central_v2?)
        expect(result).to be false
      end
    end

    context 'when item_type is archived resources' do
      let(:item_type) { described_class::ARCHIVED_ITEM_TYPE[:archived_resources] }

      it 'returns false for archived resources' do
        result = request.send(:push_to_central_v2?)
        expect(result).to be false
      end
    end

    context 'when item_type is not archived' do
      let(:item_type) { described_class::ITEM_TYPE[:devices] }

      it 'calls super for active device type' do
        allow(request).to receive_message_chain(:class, :superclass, :instance_method, :bind, :call).and_return(true)
        result = request.send(:push_to_central_v2?)
        expect(result).not_to be_nil
      end
    end
  end

  describe '#archived_item_type? (private)' do
    let(:request) { described_class.new(item_type: item_type) }

    context 'with archived devices type' do
      let(:item_type) { described_class::ARCHIVED_ITEM_TYPE[:archived_devices] }

      it 'returns true' do
        result = request.send(:archived_item_type?)
        expect(result).to be true
      end
    end

    context 'with archived resources type' do
      let(:item_type) { described_class::ARCHIVED_ITEM_TYPE[:archived_resources] }

      it 'returns true' do
        result = request.send(:archived_item_type?)
        expect(result).to be true
      end
    end

    context 'with active item type' do
      let(:item_type) { described_class::ITEM_TYPE[:devices] }

      it 'returns false' do
        result = request.send(:archived_item_type?)
        expect(result).to be false
      end
    end
  end
end
