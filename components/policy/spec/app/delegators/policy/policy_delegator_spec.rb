# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Policy::PolicyDelegator, type: :validation do
  include Policy::RiskPolicyHelper

  let(:mock_obj) { double('PolicyRecord', name: Faker::Lorem.word, module_type: :change, policy_type: :risk_policy, id: 1) }
  let(:scoper) { double_scoper }

  RSpec.shared_examples 'name_uniqueness' do |action|
    context 'name uniqueness' do
      it 'is invalid when name already exists' do
        allow(scoper).to receive(:exists?).and_return(true)
        obj = described_class.new(mock_obj, delegator_options(scoper: scoper, action: action))
        expect(obj.valid?(action)).to be(false)
        expect(obj.errors[:name]).to be_present
      end

      it 'is valid when name does not exist' do
        allow(scoper).to receive(:exists?).and_return(false)
        obj = described_class.new(mock_obj, delegator_options(scoper: scoper, action: action))
        expect(obj.valid?(action)).to be(true)
      end
    end
  end

  describe 'CREATE' do
    context 'policy limit' do
      before do
        allow(scoper).to receive(:where).and_return(scoper)
        allow(scoper).to receive(:not).and_return(scoper)
        allow(scoper).to receive(:find_by).and_return(nil)
      end

      it 'is valid when under the limit' do
        allow(scoper).to receive(:count).and_return(5)
        obj = described_class.new(mock_obj, delegator_options(scoper: scoper, action: :create))
        expect(obj.valid?(:create)).to be(true)
      end

      it 'is invalid when at or over the limit' do
        allow(scoper).to receive(:count).and_return(100)
        obj = described_class.new(mock_obj, delegator_options(scoper: scoper, action: :create, max_policies: 100))
        expect(obj.valid?(:create)).to be(false)
        expect(obj.errors[:base]).to be_present
      end
    end

    it_behaves_like 'name_uniqueness', :create
  end

  describe 'UPDATE' do
    context 'policy limit' do
      it 'does not validate policy limit' do
        allow(scoper).to receive(:where).and_return(scoper)
        allow(scoper).to receive(:not).and_return(scoper)
        allow(scoper).to receive(:find_by).and_return(nil)
        obj = described_class.new(mock_obj, delegator_options(scoper: scoper, action: :update))
        expect(obj.valid?(:update)).to be(true)
      end
    end

    it_behaves_like 'name_uniqueness', :update
  end

  describe 'DRAFT_CREATE' do
    it_behaves_like 'name_uniqueness', :draft_create

    context 'policy limit' do
      it 'does not validate policy limit' do
        allow(scoper).to receive(:where).and_return(scoper)
        allow(scoper).to receive(:not).and_return(scoper)
        allow(scoper).to receive(:find_by).and_return(nil)
        obj = described_class.new(mock_obj, delegator_options(scoper: scoper, action: :draft_create))
        expect(obj.valid?(:draft_create)).to be(true)
      end
    end
  end
end
