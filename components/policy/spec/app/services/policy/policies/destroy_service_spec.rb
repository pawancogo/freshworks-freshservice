# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../../helpers/policy/risk_policy_helper'

RSpec.describe Policy::Policies::DestroyService, type: :model do
  include Policy::RiskPolicyHelper

  let(:contract) { double('Contract') }

  describe '#call' do
    context 'soft delete (default)' do
      let(:item) do
        record = double('PolicyRecord', id: 1)
        allow(record).to receive(:soft_delete!).and_return(true)
        record
      end

      it 'calls soft_delete! and returns true' do
        service = described_class.new(item: item, contract: contract)

        expect(item).to receive(:soft_delete!)

        expect(service.call).to be(true)
        expect(service.success?).to be(true)
        expect(service.response).to eq(item)
      end

      it 'returns false when soft_delete! fails' do
        allow(item).to receive(:soft_delete!).and_return(false)

        service = described_class.new(item: item, contract: contract)

        expect(service.call).to be(false)
        expect(service.success?).to be(false)
        expect(service.response).to eq(item)
      end
    end

    context 'hard delete' do
      let(:item) do
        record = double('PolicyRecord', id: 2)
        allow(record).to receive(:destroy).and_return(true)
        record
      end

      it 'calls destroy and returns true' do
        service = described_class.new(item: item, contract: contract, hard_delete: true)

        expect(item).to receive(:destroy)
        expect(item).not_to receive(:soft_delete!)

        expect(service.call).to be(true)
        expect(service.success?).to be(true)
        expect(service.response).to eq(item)
      end

      it 'returns false when destroy fails' do
        allow(item).to receive(:destroy).and_return(false)

        service = described_class.new(item: item, contract: contract, hard_delete: true)

        expect(service.call).to be(false)
        expect(service.success?).to be(false)
      end
    end

  end
end
