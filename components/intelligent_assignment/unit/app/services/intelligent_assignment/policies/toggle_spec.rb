# frozen_string_literal: true
module IntelligentAssignment
  module Policies
    class Base
    end
  end
end

require "#{ROOT}/components/intelligent_assignment/app/services/intelligent_assignment/policies/toggle.rb"

RSpec.describe IntelligentAssignment::Policies::Toggle, type: :unit do

  let(:item) {  double('Policy') }
  let(:validator) {  double('validator') }
  let(:delegator) {  double('delegator') }
  let(:scoper) { double('scoper') }
  let(:options) { {validator: validator, delegator: delegator, scoper: scoper} }

  before do
    allow_any_instance_of(IntelligentAssignment::Policies::Base).to receive(:initialize).and_return(true)
    allow(scoper).to receive(:maximum).with(:position).and_return(10)
  end

  context 'failure' do
    it 'should return false if invalid params' do
      allow_any_instance_of(IntelligentAssignment::Policies::Base).to receive(:invalid_params?).and_return(true)
      obj = described_class.new(item: item, params: {active: true}, options: options)
      expect(obj.call).to be(false)
    end

    it 'should return false if update return false' do
      allow_any_instance_of(IntelligentAssignment::Policies::Base).to receive(:invalid_params?).and_return(false)
      allow(item).to receive(:update).and_return(false)
      obj = described_class.new(item: item, params: {active: true}, options: options)
      expect(obj.call).to be(false)
    end
  end

  context 'success' do
    it 'should return true if update is success' do
      allow_any_instance_of(IntelligentAssignment::Policies::Base).to receive(:invalid_params?).and_return(false)
      allow(item).to receive(:update).and_return(true)
      obj = described_class.new(item: item, params: {active: true}, options: options)
      expect(obj.call).to be(true)
    end

    it 'should return action as toggle' do
      obj = described_class.new(item: item, params: {active: true}, options: options)
      expect(obj.send(:action)).to be(:toggle)
    end
  end
end
