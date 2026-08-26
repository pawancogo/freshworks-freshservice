# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe IntelligentAssignment::PolicyDelegator, type: :validation do

  let(:policy) {  double(IntelligentAssignment::Policy) }
  let(:mock_obj) { double('MyMock', name: Faker::Lorem.word, module_type: 'ticket', id: 1) }

  RSpec.shared_examples 'name_uniquness' do |action|
    context 'Name Uniquness' do
     before do
       allow(policy).to receive(:where).and_return(policy)
       allow(policy).to receive(:not).and_return(policy)
       allow(policy).to receive(:count).and_return(99)
     end
     it 'Already exists' do
       allow(policy).to receive(:exists?).and_return(true)
       name_value = mock_obj.name
       obj = described_class.new(mock_obj, {scoper: policy, action: action})
       expect(obj.valid?).to be(false)
       expect(obj.errors.full_messages).to include("Name #{name_value} - Name already exists.")
     end

     it 'Not Already exist' do
       allow(policy).to receive(:exists?).and_return(false)
       obj = described_class.new(mock_obj, {scoper: policy, action: action})
       expect(obj.valid?).to be(true)
     end
   end
  end

  describe 'CREATE' do
    context 'policy limit' do
      before do
        allow(policy).to receive(:where).and_return(policy)
        allow(policy).to receive(:not).and_return(policy)
        allow(policy).to receive(:exists?).and_return(false)
      end
      it 'valid' do
        allow(policy).to receive(:count).and_return(99)
        obj = described_class.new(mock_obj, {scoper: policy, action: :create})
        expect(obj.valid?).to be(true)
      end

      it 'invalid' do
        allow(policy).to receive(:count).and_return(IntelligentAssignment::Public::Constants::MAX_POLICIES + 1)
        obj = described_class.new(mock_obj, {scoper: policy, action: :create})
        expect(obj.valid?).to be(false)
        expect(obj.errors.full_messages).to include('Maximum number of Assignment Policies for ticket exceeded')
      end
    end
    it_behaves_like 'name_uniquness', :create
  end

  describe 'UPDATE' do
    context 'policy limit' do
      it 'should not kick in' do
        allow(policy).to receive(:where).and_return(policy)
        allow(policy).to receive(:not).and_return(policy)
        allow(policy).to receive(:exists?).and_return(false)
        obj = described_class.new(mock_obj, {scoper: policy, action: :update})
        expect(obj.valid?).to be(true)
      end
    end
    it_behaves_like 'name_uniquness', :update
  end
end
