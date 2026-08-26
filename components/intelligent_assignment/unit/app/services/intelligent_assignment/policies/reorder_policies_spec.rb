# frozen_string_literal: true
module IntelligentAssignment
  module Policies
    class Base
    end
  end
end

module ApiReorderUtility
  def compare_and_reorder_with_reordered_items(*)
  end

  def clear_reorder_cache(*)
  end
end

require "#{ROOT}/components/intelligent_assignment/app/services/intelligent_assignment/policies/reorder_policies.rb"

RSpec.describe IntelligentAssignment::Policies::ReorderPolicies, type: :unit do

  let(:item) { double('Policy') }
  let(:validator) { double('validator') }
  let(:delegator) { double('delegator') }
  let(:scoper) { double('scoper', active: []) }
  let(:params) { { reorderlist: {}, initial_items_position: {}, reordered_items: [] } }
  let(:options) { { validator: validator, delegator: delegator, scoper: scoper } }

  before do
    allow_any_instance_of(IntelligentAssignment::Policies::Base).to receive(:initialize).and_return(true)
  end

  context 'failure' do
    it 'should return false if invalid params' do
      allow_any_instance_of(IntelligentAssignment::Policies::Base).to receive(:invalid_params?).and_return(true)
      obj = described_class.new(item: item, params: params, options: options)
      expect(obj.call).to be(false)
    end
  end

  context 'success' do
    it 'should return truthy value when reordering succeeds' do
      allow_any_instance_of(IntelligentAssignment::Policies::Base).to receive(:invalid_params?).and_return(false)
      allow_any_instance_of(IntelligentAssignment::Policies::ReorderPolicies).to receive(:compare_and_reorder_with_reordered_items).and_return([double('Policy')])
      obj = described_class.new(item: item, params: params, options: options)
      expect(obj.call).to be_truthy
    end

    it 'should return action as reorder_policies' do
      obj = described_class.new(item: item, params: params, options: options)
      expect(obj.send(:action)).to be(:reorder_policies)
    end
  end
end
