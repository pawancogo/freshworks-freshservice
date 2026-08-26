# frozen_string_literal: true
require 'spec_helper'
require Rails.root.join('components/intelligent_assignment/spec/helper/intelligent_assignment/policy_helper')

RSpec.describe Sandbox::Transformer::AssignmentPolicyTransformer, type: :helper do
  include ::IntelligentAssignment::PolicyHelper

  context "#transform_pre_creation_data" do
   it 'should transform model_data' do
     hash_data = assignment_policy_parameter
     expect_any_instance_of(described_class).to receive(:transform_condition_data).with(hash_data)
     described_class.new.transform_pre_creation_data(hash_data)
   end
 end

  context '#transform_diff_calculation_data' do
    it 'should transform model_data' do
      hash_data = assignment_policy_parameter
      expect_any_instance_of(described_class).to receive(:transform_condition_data).with(hash_data)
      described_class.new.transform_diff_calculation_data(hash_data)
    end
  end

  context '#transform_data' do

    it 'should transform condition_data if condition data is present' do
      hash_data = assignment_policy_parameter
      transformer = described_class.new
      expect(transformer).to receive(:transform_condition_data).with(hash_data).and_call_original
      expect(transformer).to receive(:filter_comp_transform_data).with(hash_data[:data][:conditions]).and_call_original
      transformer.instance_variable_set(:@field_transform_mapper, {})
      transformer.transform_data(hash_data, {})
    end

    it 'should not transform if condition_data has any other key than all or any' do
      hash_data = assignment_policy_parameter({conditions: { Faker::Lorem.characters(number: 4) => {} }})
      transformer = described_class.new
      expect(transformer).to receive(:transform_condition_data).with(hash_data).and_call_original
      expect(transformer).not_to receive(:filter_comp_transform_data).with(hash_data[:data][:conditions])
      transformer.instance_variable_set(:@field_transform_mapper, {})
      transformer.transform_data(hash_data, {})
    end

    it 'should not transform if condition_data has no key' do
      hash_data = assignment_policy_parameter({conditions: {}})
      transformer = described_class.new
      expect(transformer).not_to receive(:transform_condition_data).with(hash_data).and_call_original
      transformer.instance_variable_set(:@field_transform_mapper, {})
      transformer.transform_data(hash_data, {})
    end

    it 'should transform module_type to integer' do
      hash_data = assignment_policy_parameter({ module_type: :ticket })
      transformer = described_class.new
      expect(transformer).to receive(:transform_condition_data).with(hash_data).and_call_original
      expect(transformer).to receive(:filter_comp_transform_data).with(hash_data[:data][:conditions]).and_call_original
      transformer.instance_variable_set(:@field_transform_mapper, {})
      expect(transformer.transform_data(hash_data, {})[:module_type]).to eq(1)
    end

    it 'should return same assignment_config' do
      hash_data = assignment_policy_parameter({ module_type: :ticket })
      transformer = described_class.new
      expect(transformer).to receive(:transform_condition_data).with(hash_data).and_call_original
      expect(transformer).to receive(:filter_comp_transform_data).with(hash_data[:data][:conditions]).and_call_original
      transformer.instance_variable_set(:@field_transform_mapper, {})
      transformed_data = transformer.transform_data(hash_data, {})
      expect(transformed_data[:data][:assignment_config]).to eq({
                availability: true,
                load_score: 70,
                skill_score: 30
            })
    end
  end
end
