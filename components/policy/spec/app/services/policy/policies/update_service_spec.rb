# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../../helpers/policy/risk_policy_helper'

RSpec.describe Policy::Policies::UpdateService, type: :model do
  include Policy::RiskPolicyHelper

  let(:workspace) { double('Workspace', display_id: 1) }

  let(:validator) do
    v = double('Validator')
    allow(v).to receive(:valid?).and_return(true)
    v
  end

  let(:delegator) do
    d = double('Delegator')
    allow(d).to receive(:valid?).and_return(true)
    d
  end

  let(:contract) do
    c = double('Contract')
    allow(c).to receive(:assign_attributes)
    c
  end

  let(:item) do
    record = double('PolicyRecord', id: 1, updated_by: nil)
    allow(record).to receive(:updated_by=)
    allow(record).to receive(:save).and_return(true)
    record
  end

  let(:params) { { name: 'Updated Policy', description: 'Updated desc' } }
  let(:options) { { validator: validator, delegator: delegator, workspace: workspace } }

  describe '#call' do
    it 'updates the item successfully' do
      service = described_class.new(item: item, params: params, contract: contract, options: options)

      expect(service.call).to be_truthy
      expect(service.success?).to be(true)
      expect(service.response).to eq(item)
    end

    it 'sets updated_by to current user' do
      allow(User).to receive(:current).and_return(double('User', id: 42))
      expect(item).to receive(:updated_by=).with(42)

      service = described_class.new(item: item, params: params, contract: contract, options: options)
      service.call
    end

    it 'fails when param validation fails' do
      allow(validator).to receive(:valid?).and_return(false)

      service = described_class.new(item: item, params: params, contract: contract, options: options)

      expect(service.call).to be(false)
      expect(service.failure?).to be(true)
    end

    it 'fails when db validation fails' do
      allow(delegator).to receive(:valid?).and_return(false)

      service = described_class.new(item: item, params: params, contract: contract, options: options)

      expect(service.call).to be(false)
      expect(service.failure?).to be(true)
    end

    it 'fails when save fails' do
      allow(item).to receive(:save).and_return(false)

      service = described_class.new(item: item, params: params, contract: contract, options: options)
      service.call

      expect(service.success?).to be(false)
      expect(service.failure?).to be(true)
    end

    it 'sanitizes name and description params' do
      xss_params = { name: '<script>alert("xss")</script>Test', description: '<b>Bold</b>' }

      expect(RailsFullSanitizer).to receive(:sanitize).with('<script>alert("xss")</script>Test').and_return('Test')
      expect(RailsFullSanitizer).to receive(:sanitize).with('<b>Bold</b>').and_return('Bold')

      service = described_class.new(item: item, params: xss_params, contract: contract, options: options)
      service.call

      expect(xss_params[:name]).to eq('Test')
      expect(xss_params[:description]).to eq('Bold')
    end
  end
end
