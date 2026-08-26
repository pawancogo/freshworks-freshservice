# frozen_string_literal: true
module IntelligentAssignment
  module Policies
    class Base
    end
  end
end

require "#{ROOT}/components/intelligent_assignment/app/services/intelligent_assignment/policies/update.rb"

RSpec.describe IntelligentAssignment::Policies::Update, type: :unit do

  let(:item) {  double('Policy') }
  let(:validator) {  double('validator') }
  let(:delegator) {  double('delegator') }
  let(:options) { {validator: validator, delegator: delegator} }

  before do
    allow_any_instance_of(IntelligentAssignment::Policies::Base).to receive(:initialize).and_return(true)
    allow_any_instance_of(IntelligentAssignment::Policies::Base).to receive(:before_validation).and_return(true)
  end

  context 'failure' do
    it 'should return false if invalid_params? returns true' do
      allow_any_instance_of(IntelligentAssignment::Policies::Base).to receive(:invalid_params?).and_return(true)
      obj = described_class.new(item: item, params: nil, options: {validator: validator, delegator: delegator} )
      expect(obj.call).to be(false)
    end

    it 'should return false if invalid_db_data? returns true' do
      allow_any_instance_of(IntelligentAssignment::Policies::Base).to receive(:invalid_params?).and_return(false)
      allow_any_instance_of(IntelligentAssignment::Policies::Base).to receive(:assign_attributes).and_return(true)
      allow_any_instance_of(IntelligentAssignment::Policies::Base).to receive(:invalid_db_data?).and_return(true)
      obj = described_class.new(item: item, params: nil, options: {validator: validator, delegator: delegator} )
      expect(obj.call).to be(false)
    end

    it 'should return false if save returns false' do
      allow_any_instance_of(IntelligentAssignment::Policies::Base).to receive(:invalid_params?).and_return(false)
      allow_any_instance_of(IntelligentAssignment::Policies::Base).to receive(:assign_attributes).and_return(true)
      allow_any_instance_of(IntelligentAssignment::Policies::Base).to receive(:invalid_db_data?).and_return(false)
      allow(item).to receive(:save).and_return(false)
      obj = described_class.new(item: item, params: nil, options: {validator: validator, delegator: delegator} )
      expect(obj.call).to be(false)
    end
  end

  context 'success' do
    it 'should return true if save is successs' do
      allow_any_instance_of(IntelligentAssignment::Policies::Base).to receive(:invalid_params?).and_return(false)
      allow_any_instance_of(IntelligentAssignment::Policies::Base).to receive(:assign_attributes).and_return(true)
      allow_any_instance_of(IntelligentAssignment::Policies::Base).to receive(:invalid_db_data?).and_return(false)
      allow(item).to receive(:save).and_return(true)
      obj = described_class.new(item: item, params: nil, options: {validator: validator, delegator: delegator} )
      expect(obj.call).to be(true)
    end

    it 'should return action as update' do
      obj = described_class.new(item: item, params: nil, options: {validator: validator, delegator: delegator} )
      expect(obj.send(:action)).to be(:update)
    end
  end
end
