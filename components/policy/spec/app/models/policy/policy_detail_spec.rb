# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Policy::PolicyDetail, type: :model do
  include Policy::RiskPolicyHelper

  let(:policy_record) { create_risk_policy(risk_policy_params) }
  let(:policy_detail) { policy_record.policy_detail }

  describe '#condition_data' do
    it 'returns empty hash when value is blank' do
      policy_detail.update_column(:condition_data, nil)
      expect(policy_detail.reload.condition_data).to eq({})
    end

    it 'returns HashWithIndifferentAccess from json column' do
      json_data = { all: [{ name: 'status', value: '2' }] }.to_json
      policy_detail.update_column(:condition_data, json_data)

      result = policy_detail.reload.condition_data
      expect(result).to be_a(HashWithIndifferentAccess)
      expect(result['all']).to be_present
    end

    it 'parses JSON string when raw value is a String' do
      allow(policy_detail).to receive(:[]).with(:condition_data).and_return('{"all":[]}')
      result = policy_detail.condition_data
      expect(result).to be_a(HashWithIndifferentAccess)
      expect(result['all']).to eq([])
    end
  end

  describe '#condition_data=' do
    it 'converts hash to JSON string' do
      policy_detail.condition_data = { all: [{ name: 'test' }] }
      expect(policy_detail[:condition_data]).to be_a(String)
    end

    it 'stores string value directly' do
      json_str = '{"all":[]}'
      policy_detail.condition_data = json_str
      expect(policy_detail[:condition_data]).to eq(json_str)
    end
  end

  describe '#action_data' do
    it 'returns empty hash when value is blank' do
      policy_detail.update_column(:action_data, nil)
      expect(policy_detail.reload.action_data).to eq({})
    end

    it 'returns HashWithIndifferentAccess from json column' do
      json_data = { risk_profile_id: 1 }.to_json
      policy_detail.update_column(:action_data, json_data)

      result = policy_detail.reload.action_data
      expect(result).to be_a(HashWithIndifferentAccess)
      expect(result['risk_profile_id']).to eq(1)
    end

    it 'parses JSON string when raw value is a String' do
      allow(policy_detail).to receive(:[]).with(:action_data).and_return('{"risk_profile_id":99}')
      result = policy_detail.action_data
      expect(result).to be_a(HashWithIndifferentAccess)
      expect(result['risk_profile_id']).to eq(99)
    end
  end

  describe '#action_data=' do
    it 'converts hash to JSON string' do
      policy_detail.action_data = { risk_profile_id: 42 }
      expect(policy_detail[:action_data]).to be_a(String)
    end

    it 'stores string value directly' do
      json_str = '{"risk_profile_id":99}'
      policy_detail.action_data = json_str
      expect(policy_detail[:action_data]).to eq(json_str)
    end
  end
end
