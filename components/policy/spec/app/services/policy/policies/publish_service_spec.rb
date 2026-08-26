# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Policy::Policies::PublishService, type: :model do
  let(:workspace) { double('Workspace', display_id: 1) }

  let(:validator) do
    v = double('Validator')
    allow(v).to receive(:valid?).and_return(true)
    v
  end

  let(:delegator) do
    d = double('Delegator')
    allow(d).to receive(:valid?).and_return(true)
    allow(d).to receive(:exclude_ids=)
    d
  end

  let(:contract) do
    c = double('Contract')
    allow(c).to receive(:assign_attributes)
    allow(c).to receive(:delegator_for).and_return(delegator)
    allow(c).to receive(:validator_for).and_return(validator)
    allow(c).to receive(:scoper).and_return(scoper)
    c
  end

  let(:scoper) do
    s = double('Scoper')
    allow(s).to receive(:where).and_return(s)
    allow(s).to receive(:maximum).and_return(5)
    s
  end

  let(:params) { { name: 'Test Policy', description: 'Desc' } }

  describe '#call' do
    context 'when item is already published' do
      let(:item) do
        record = double('PublishedPolicy', published?: true, published_policy: nil, updated_by: nil)
        allow(record).to receive(:updated_by=)
        allow(record).to receive(:save).and_return(true)
        record
      end

      it 'delegates to UpdateService and succeeds' do
        service = described_class.new(item: item, params: params, contract: contract, workspace: workspace)

        expect(service.call).to be_truthy
        expect(service.success?).to be(true)
        expect(service.response).to eq(item)
      end

      it 'returns failure when UpdateService validation fails' do
        allow(validator).to receive(:valid?).and_return(false)

        service = described_class.new(item: item, params: params, contract: contract, workspace: workspace)

        expect(service.call).to be_falsey
        expect(service.success?).to be(false)
      end
    end

    context 'when item is a draft with a published parent' do
      let(:parent) do
        record = double('ParentPolicy', id: 99, updated_by: nil)
        allow(record).to receive(:updated_by=)
        allow(record).to receive(:save).and_return(true)
        record
      end

      let(:item) do
        record = double('DraftWithParent', id: 50, published?: false, published_policy: parent)
        allow(record).to receive(:destroy!).and_return(true)
        record
      end

      it 'updates the parent and destroys the draft' do
        service = described_class.new(item: item, params: params, contract: contract, workspace: workspace)

        expect(item).to receive(:destroy!)

        expect(service.call).to be(true)
        expect(service.success?).to be(true)
      end

      it 'does not destroy draft when UpdateService fails' do
        allow(validator).to receive(:valid?).and_return(false)

        service = described_class.new(item: item, params: params, contract: contract, workspace: workspace)

        expect(item).not_to receive(:destroy!)
        service.call
        expect(service.success?).to be(false)
      end

      it 'passes draft id in exclude_ids to the delegator' do
        expect(delegator).to receive(:exclude_ids=).with([item.id])

        service = described_class.new(item: item, params: params, contract: contract, workspace: workspace)
        service.call
      end
    end

    context 'when item is a standalone draft' do
      let(:policy_class) do
        klass = double('PolicyClass')
        allow(klass).to receive(:transaction).and_yield
        klass
      end

      let(:item) do
        record = double('StandaloneDraft', id: 10, published?: false, published_policy: nil, updated_by: nil, class: policy_class)
        allow(record).to receive(:assign_attributes)
        allow(record).to receive(:updated_by=)
        allow(record).to receive(:save).and_return(true)
        record
      end

      let(:active_scope) do
        s = double('ActiveScope')
        allow(s).to receive(:lock).and_return(s)
        allow(s).to receive(:maximum).and_return(5)
        s
      end

      let(:scoper) do
        s = double('Scoper')
        allow(s).to receive(:where).and_return(s)
        allow(s).to receive(:active).and_return(active_scope)
        allow(s).to receive(:maximum).and_return(5)
        s
      end

      it 'sets published status, active, and next position' do
        expect(item).to receive(:assign_attributes).with(status: :published, active: true, position: 6)
        service = described_class.new(item: item, params: params, contract: contract, workspace: workspace)
        expect(service.call).to be_truthy
        expect(service.success?).to be(true)
      end

      it 'assigns position 1 when no active policies exist' do
        allow(active_scope).to receive(:maximum).and_return(nil)
        expect(item).to receive(:assign_attributes).with(status: :published, active: true, position: 1)
        service = described_class.new(item: item, params: params, contract: contract, workspace: workspace)
        service.call
      end
    end
  end
end
