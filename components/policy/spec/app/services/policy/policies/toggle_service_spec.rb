# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Policy::Policies::ToggleService, type: :model do
  let(:workspace) { double('Workspace', display_id: 1) }

  let(:scoper) do
    s = double('Scoper')
    allow(s).to receive(:where).with(active: true).and_return(s)
    allow(s).to receive(:maximum).with(:position).and_return(5)
    s
  end

  let(:contract) do
    c = double('Contract')
    allow(c).to receive(:scoper).and_return(scoper)
    c
  end

  describe '#call' do
    context 'when item is active' do
      let(:item) do
        record = double('ActivePolicy', id: 1, active?: true)
        allow(record).to receive(:assign_attributes)
        allow(record).to receive(:save).and_return(true)
        record
      end

      it 'deactivates by setting active=false and position=nil' do
        expect(item).to receive(:assign_attributes).with(active: false, position: nil)

        service = described_class.new(item: item, contract: contract, workspace: workspace)

        expect(service.call).to be(true)
        expect(service.success?).to be(true)
        expect(service.response).to eq(item)
      end

      it 'returns failure when save fails' do
        allow(item).to receive(:save).and_return(false)

        service = described_class.new(item: item, contract: contract, workspace: workspace)

        expect(service.call).to be(false)
        expect(service.success?).to be(false)
        expect(service.response).to eq(item)
      end
    end

    context 'when item is inactive' do
      let(:policy_class) do
        klass = double('PolicyClass')
        allow(klass).to receive(:transaction).and_yield
        klass
      end

      let(:active_scope) do
        s = double('ActiveScope')
        allow(s).to receive(:lock).and_return(s)
        allow(s).to receive(:maximum).with(:position).and_return(5)
        s
      end

      let(:scoper) do
        s = double('Scoper')
        allow(s).to receive(:where).with(active: true).and_return(s)
        allow(s).to receive(:active).and_return(active_scope)
        allow(s).to receive(:maximum).with(:position).and_return(5)
        s
      end

      let(:item) do
        record = double('InactivePolicy', id: 2, active?: false, class: policy_class)
        allow(record).to receive(:assign_attributes)
        allow(record).to receive(:save).and_return(true)
        record
      end

      it 'activates with next available position' do
        expect(item).to receive(:assign_attributes).with(active: true, position: 6)

        service = described_class.new(item: item, contract: contract, workspace: workspace)

        expect(service.call).to be(true)
        expect(service.success?).to be(true)
      end

      it 'assigns position 1 when no active policies exist' do
        allow(active_scope).to receive(:maximum).with(:position).and_return(nil)
        expect(item).to receive(:assign_attributes).with(active: true, position: 1)

        service = described_class.new(item: item, contract: contract, workspace: workspace)
        service.call
      end

      it 'returns failure when save fails' do
        allow(item).to receive(:save).and_return(false)

        service = described_class.new(item: item, contract: contract, workspace: workspace)

        expect(service.call).to be(false)
        expect(service.success?).to be(false)
      end
    end
  end
end
