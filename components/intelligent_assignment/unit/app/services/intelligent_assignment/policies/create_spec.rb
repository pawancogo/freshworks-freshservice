# frozen_string_literal: true
module IntelligentAssignment
  module Policies
    class Base
    end
  end
end

require "#{ROOT}/components/intelligent_assignment/app/services/intelligent_assignment/policies/create.rb"

RSpec.describe IntelligentAssignment::Policies::Create, type: :unit do

  let(:item) {  double('Policy') }
  let(:validator) {  double('validator') }
  let(:delegator) {  double('delegator') }
  let(:options) { {validator: validator, delegator: delegator} }

  before do
    allow_any_instance_of(IntelligentAssignment::Policies::Base).to receive(:initialize).and_return(true)
    allow_any_instance_of(IntelligentAssignment::Policies::Base).to receive(:before_validation)
    allow_any_instance_of(IntelligentAssignment::Policies::Base).to receive(:assign_attributes)
  end

  context 'failure' do
    it 'should return false if invalid params is true' do
      allow_any_instance_of(IntelligentAssignment::Policies::Base).to receive(:invalid_params?).and_return(true)
      obj = described_class.new(item: item, params: nil, options: {validator: validator, delegator: delegator} )
      expect(obj.call).to be(false)
    end

    it 'should return false if invalid db data is true' do
      allow_any_instance_of(IntelligentAssignment::Policies::Base).to receive(:invalid_params?).and_return(false)
      allow_any_instance_of(IntelligentAssignment::Policies::Base).to receive(:invalid_db_data?).and_return(true)
      obj = described_class.new(item: item, params: nil, options: {validator: validator, delegator: delegator} )
      expect(obj.call).to be(false)
    end

    it 'should return false if item.save is false' do
      allow_any_instance_of(IntelligentAssignment::Policies::Base).to receive(:invalid_params?).and_return(false)
      allow_any_instance_of(IntelligentAssignment::Policies::Base).to receive(:invalid_db_data?).and_return(false)
      allow(item).to receive(:save).and_return(false)
      obj = described_class.new(item: item, params: nil, options: {validator: validator, delegator: delegator} )
      expect(obj.call).to be(false)
    end
  end

  context 'create' do
    it 'should return true if save succeeds' do
      allow_any_instance_of(IntelligentAssignment::Policies::Base).to receive(:invalid_params?).and_return(false)
      allow_any_instance_of(IntelligentAssignment::Policies::Base).to receive(:invalid_db_data?).and_return(false)
      allow(item).to receive(:save).and_return(true)
      obj = described_class.new(item: item, params: nil, options: {validator: validator, delegator: delegator} )
      expect(obj.call).to be(true)
    end

    it 'should return action as create' do
      obj = described_class.new(item: item, params: nil, options: {validator: validator, delegator: delegator} )
      expect(obj.send(:action)).to be(:create)
    end
  end
end
