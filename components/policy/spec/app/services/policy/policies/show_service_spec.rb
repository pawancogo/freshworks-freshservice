# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Policy::Policies::ShowService, type: :model do
  let(:workspace) { double('Workspace', display_id: 1) }
  let(:item) { double('PolicyRecord', id: 1, name: 'Test Policy') }
  let(:contract) { double('Contract') }
  let(:meta_data) { { filters: [{ name: 'priority', options: %w[low medium high] }] } }

  before do
    allow(Account).to receive(:current).and_return(double('Account', id: 99))
    allow_any_instance_of(described_class).to receive(:load_meta_data).and_return(meta_data)
  end

  describe '#call' do
    it 'returns the item as the response' do
      service = described_class.new(item: item, contract: contract)
      service.call

      expect(service.response).to eq(item)
      expect(service.success?).to be(true)
    end

    it 'loads meta data via FilterComponentHelper' do
      service = described_class.new(item: item, contract: contract)
      service.call

      expect(service.meta).to eq(meta_data)
    end
  end

  describe '#meta' do
    it 'returns empty hash when call has not been invoked' do
      service = described_class.new(item: item, contract: contract)

      expect(service.meta).to eq({})
    end
  end
end
