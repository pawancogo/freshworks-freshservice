# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Policy::Policies::IndexService, type: :service do
  let(:workspace) { double('Workspace', display_id: 1) }
  let(:ordered_scope) { double('OrderedScope') }

  let(:scoper) do
    s = double('Scoper')
    allow(s).to receive(:not_deleted).and_return(s)
    allow(s).to receive(:standalone).and_return(s)
    allow(s).to receive(:includes).and_return(s)
    allow(s).to receive(:search_by_name).and_return(s)
    # search_with_parent_resolution: matched.where.not(...).pluck, matched.standalone.ids, base_scope.standalone.where(id: ...)
    allow(s).to receive(:where).and_return(s)
    allow(s).to receive(:not).and_return(s)
    allow(s).to receive(:pluck).and_return([10])
    allow(s).to receive(:ids).and_return([20])
    allow(s).to receive(:order).and_return(ordered_scope)
    s
  end

  let(:contract) do
    c = double('Contract')
    allow(c).to receive(:scoper).and_return(scoper)
    allow(c).to receive(:associated_models).and_return([:policy_detail])
    allow(c).to receive(:apply_filters).and_return(scoper)
    c
  end

  describe '#call' do
    it 'returns scoped policies ordered by position' do
      service = described_class.new(workspace: workspace, params: {}, contract: contract)

      expect(service.call).to be(true)
      expect(service.success?).to be(true)
      expect(service.response[:policies]).to eq(ordered_scope)
    end

    it 'applies filters from params via contract' do
      filter_params = { active: true }

      expect(contract).to receive(:apply_filters).with(scoper, filter_params).and_return(scoper)

      service = described_class.new(workspace: workspace, params: filter_params, contract: contract)
      service.call
    end

    it 'applies search_by_name when search_term is present' do
      expect(scoper).to receive(:search_by_name).with('fire').and_return(scoper)

      service = described_class.new(workspace: workspace, params: { search_term: 'fire' }, contract: contract)
      service.call
    end

    it 'does not apply search_by_name when search_term is blank' do
      expect(scoper).not_to receive(:search_by_name)

      service = described_class.new(workspace: workspace, params: { search_term: '' }, contract: contract)
      service.call
    end

    it 'uses [:policy_detail] includes in compact mode' do
      expect(scoper).to receive(:includes).with([:policy_detail]).and_return(scoper)

      service = described_class.new(workspace: workspace, params: {}, contract: contract, compact: true)
      service.call
    end

    it 'uses contract associated_models in non-compact mode' do
      expect(contract).to receive(:associated_models).and_return([:policy_detail, :draft_policy])
      expect(scoper).to receive(:includes).with([:policy_detail, :draft_policy]).and_return(scoper)

      service = described_class.new(workspace: workspace, params: {}, contract: contract, compact: false)
      service.call
    end

    it 'always applies not_deleted scope' do
      expect(scoper).to receive(:not_deleted).and_return(scoper)

      service = described_class.new(workspace: workspace, params: {}, contract: contract)
      service.call
    end
  end
end
