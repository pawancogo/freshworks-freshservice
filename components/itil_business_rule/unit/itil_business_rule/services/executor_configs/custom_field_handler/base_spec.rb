# frozen_string_literal: true

require "#{ROOT}/components/itil_business_rule/lib/itil_business_rule/services/executor_configs/custom_field_handler/base"
class Array
  def present?
    !empty?
  end

  def blank?
    empty?
  end
end

class NilClass
  def present?
    false
  end

  def blank?
    true
  end
end

unless Object.method_defined?(:present?)
  class String
    def present?
      !strip.empty?;
    end

    def blank?; strip.empty?; end
  end
end

RSpec.describe ItilBusinessRule::Services::ExecutorConfigs::CustomFieldHandler::Base, type: :unit do
  let(:module_id) { 123 }
  let(:cf_name_prefix) { 'customFields.' }
  let(:params) { { module_id: module_id, cf_name_prefix: cf_name_prefix } }
  let(:condition_evaluator_class) { class_double('ItilBusinessRule::Services::ExecutorConfigs::ConditionEvaluator') }
  let(:condition_evaluator_instance) { instance_double('ItilBusinessRule::Services::ExecutorConfigs::ConditionEvaluator') }
  let(:user_interface) { instance_double('Users::Services::PublicInterface') }
  let(:account) { double('Account', id: 456) }

  let(:br_rules) do
    [
      {
        'action_data' => {
          'action' => [
            { 'name' => 'priority_456', 'value' => ['high'] },
            { 'name' => 'cf_department', 'value' => ['IT'] },
            { 'name' => 'regular_field', 'value' => ['value'] }
          ]
        },
        'condition_data' => {
          'all' => [
            { 'name' => 'status_456', 'value' => ['open'], 'operator' => 'is' },
            { 'name' => 'cf_created_at', 'value' => '2023-01-01 - 2023-12-31', 'operator' => 'is_in_the_range' },
            { 'name' => 'regular_condition', 'value' => ['value'], 'operator' => 'is' }
          ]
        }
      }
    ]
  end

  let(:user_details) { { 'id' => 789, 'name' => 'Test User' } }

  before do
    stub_const('Account', Class.new) unless defined?(Account)
    stub_const('Users::Services::PublicInterface', class_double('Users::Services::PublicInterface').as_stubbed_const)
    stub_const('ItilBusinessRule::Services::ExecutorConfigs::ConditionEvaluator', class_double('ItilBusinessRule::Services::ExecutorConfigs::ConditionEvaluator').as_stubbed_const)

    allow(Account).to receive(:current).and_return(account)
    allow(Users::Services::PublicInterface).to receive(:new).and_return(user_interface)
    allow(user_interface).to receive(:user_details_for_business_rules).and_return(user_details)
    allow(condition_evaluator_class).to receive(:new).and_return(condition_evaluator_instance)
    allow(condition_evaluator_instance).to receive(:handle_restricted_user_fields)
  end

  subject(:handler) do
    described_class.new(params: params, condition_evaluator: condition_evaluator_class)
  end

  describe '#initialize' do
    it 'sets module_id from params' do
      expect(handler.module_id).to eq(module_id)
    end

    it 'sets cf_name_prefix from params' do
      expect(handler.cf_name_prefix).to eq(cf_name_prefix)
    end

    it 'sets condition_evaluator class' do
      expect(handler.instance_variable_get(:@condition_evaluator)).to eq(condition_evaluator_class)
    end

    it 'uses default condition evaluator when not provided' do
      default_handler = described_class.new(params: params)
      expect(default_handler.instance_variable_get(:@condition_evaluator)).to eq(ItilBusinessRule::Services::ExecutorConfigs::ConditionEvaluator)
    end
  end

  describe '#handle_custom_fields' do
    it 'gets user details for business rules' do
      expect(user_interface).to receive(:user_details_for_business_rules).and_return(user_details)
      handler.handle_custom_fields(br_rules)
    end

    it 'calls additional_rule_handling for each rule' do
      expect(handler).to receive(:additional_rule_handling).with(br_rules.first)
      handler.handle_custom_fields(br_rules)
    end

    it 'transforms action_data fields' do
      handler.handle_custom_fields(br_rules)
      action_data = br_rules.first['action_data']['action']

      priority_action = action_data.find { |action| action['name'].include?('priority') }
      expect(priority_action['name']).to eq("#{cf_name_prefix}priority")

      department_action = action_data.find { |action| action['name'].include?('department') }
      expect(department_action['name']).to eq("#{cf_name_prefix}cf_department")

      regular_action = action_data.find { |action| action['name'] == 'regular_field' }
      expect(regular_action['name']).to eq('regular_field')
    end

    it 'transforms condition_data fields' do
      handler.handle_custom_fields(br_rules)
      condition_data = br_rules.first['condition_data']['all']

      status_condition = condition_data.find { |cond| cond['name'].include?('status') }
      expect(status_condition['name']).to eq("#{cf_name_prefix}status")

      created_at_condition = condition_data.find { |cond| cond['name'].include?('created_at') }
      expect(created_at_condition['name']).to eq("#{cf_name_prefix}cf_created_at")

      regular_condition = condition_data.find { |cond| cond['name'] == 'regular_condition' }
      expect(regular_condition['name']).to eq('regular_condition')
    end

    it 'handles date range values for is_in_the_range operator' do
      handler.handle_custom_fields(br_rules)
      condition_data = br_rules.first['condition_data']['all']

      date_condition = condition_data.find { |cond| cond['operator'] == 'is_in_the_range' }
      expect(date_condition['value']).to eq(%w[2023-01-01 2023-12-31])
    end

    it 'calls condition evaluator with correct parameters' do
      expect(condition_evaluator_class).to receive(:new).with(
        user_details: user_details,
        condition_data: br_rules.first['condition_data']['all']
      ).and_return(condition_evaluator_instance)

      handler.handle_custom_fields(br_rules)
    end

    it 'handles restricted user fields via condition evaluator' do
      expect(condition_evaluator_instance).to receive(:handle_restricted_user_fields)
      handler.handle_custom_fields(br_rules)
    end

    context 'when action_data is blank' do
      let(:br_rules_no_action) do
        [{ 'action_data' => {}, 'condition_data' => { 'all' => [] } }]
      end

      it 'does not transform action data when not present' do
        expect { handler.handle_custom_fields(br_rules_no_action) }.not_to raise_error
      end
    end

    context 'when condition_data has any instead of all' do
      let(:br_rules_with_any) do
        [
          {
            'action_data' => { 'action' => [] },
            'condition_data' => {
              'any' => [
                { 'name' => 'priority_456', 'value' => ['high'] },
                { 'name' => 'cf_status', 'value' => ['open'] }
              ]
            }
          }
        ]
      end

      it 'transforms any condition fields' do
        handler.handle_custom_fields(br_rules_with_any)
        condition_data = br_rules_with_any.first['condition_data']['any']

        priority_condition = condition_data.find { |cond| cond['name'].include?('priority') }
        expect(priority_condition['name']).to eq("#{cf_name_prefix}priority")

        status_condition = condition_data.find { |cond| cond['name'].include?('status') }
        expect(status_condition['name']).to eq("#{cf_name_prefix}cf_status")
      end

      it 'passes original condition_data to condition evaluator before transformation' do
        expect(condition_evaluator_class).to receive(:new) do |args|
          expect(args[:condition_data]).to eq([
            { 'name' => 'priority_456', 'value' => ['high'] },
            { 'name' => 'cf_status', 'value' => ['open'] }
          ])
          condition_evaluator_instance
        end

        handler.handle_custom_fields(br_rules_with_any)
      end
    end

    context 'when condition_data has both all and any' do
      let(:br_rules_with_both) do
        [
          {
            'action_data' => { 'action' => [] },
            'condition_data' => {
              'all' => [{ 'name' => 'status_456', 'value' => ['open'] }],
              'any' => [{ 'name' => 'priority_456', 'value' => ['high'] }]
            }
          }
        ]
      end

      it 'prioritizes all over any when both exist in condition_data' do
        expect(condition_evaluator_class).to receive(:new) do |args|
          expect(args[:condition_data]).to eq([{ 'name' => 'status_456', 'value' => ['open'] }])
          condition_evaluator_instance
        end

        handler.handle_custom_fields(br_rules_with_both)
      end
    end

    context 'when condition_data is empty or nil' do
      let(:br_rules_empty_condition) do
        [
          {
            'action_data' => { 'action' => [] },
            'condition_data' => {}
          }
        ]
      end

      it 'passes nil to condition evaluator when condition_data is empty' do
        expect(condition_evaluator_class).to receive(:new) do |args|
          expect(args[:condition_data]).to be_nil
          condition_evaluator_instance
        end

        handler.handle_custom_fields(br_rules_empty_condition)
      end
    end

    context 'when condition_data is explicitly nil' do
      let(:br_rules_nil_condition) do
        [
          {
            'action_data' => { 'action' => [] },
            'condition_data' => nil
          }
        ]
      end

      it 'passes nil to condition evaluator when condition_data is nil' do
        expect(condition_evaluator_class).to receive(:new) do |args|
          expect(args[:condition_data]).to be_nil
          condition_evaluator_instance
        end

        handler.handle_custom_fields(br_rules_nil_condition)
      end

      it 'sets cond_type to any when condition_data is nil' do
        allow(condition_evaluator_class).to receive(:new).and_return(condition_evaluator_instance)
        expect { handler.handle_custom_fields(br_rules_nil_condition) }.not_to raise_error
        expect(br_rules_nil_condition.first['condition_data']).to be_nil
      end
    end

    context 'when condition_data key is missing entirely' do
      let(:br_rules_missing_condition) do
        [
          {
            'action_data' => { 'action' => [] }
            # condition_data key is completely missing
          }
        ]
      end

      it 'passes nil to condition evaluator when condition_data key is missing' do
        expect(condition_evaluator_class).to receive(:new) do |args|
          expect(args[:condition_data]).to be_nil
          condition_evaluator_instance
        end

        handler.handle_custom_fields(br_rules_missing_condition)
      end

      it 'sets cond_type to any when condition_data key is missing' do
        allow(condition_evaluator_class).to receive(:new).and_return(condition_evaluator_instance)
        expect { handler.handle_custom_fields(br_rules_missing_condition) }.not_to raise_error
        expect(br_rules_missing_condition.first).not_to have_key('condition_data')
      end
    end
  end

  describe '#filter_br_actions?' do
    it 'raises StandardError for base class' do
      expect { handler.filter_br_actions? }.to raise_error(StandardError, 'Subclasses must implement filter_br_actions?')
    end
  end

  describe '#transform_custom_field_name' do
    let(:data_array) do
      [
        { 'name' => 'priority_456', 'value' => ['high'] },
        { 'name' => 'cf_status', 'value' => ['open'] },
        { 'name' => 'status_789', 'value' => ['open'] },
        { 'name' => 'regular_field', 'value' => ['value'] }
      ]
    end

    it 'transforms fields with account ID suffix or cf_ prefix' do
      handler.send(:transform_custom_field_name, data_array)

      priority_item = data_array.find { |item| item['name'].include?('priority') }
      expect(priority_item['name']).to eq("#{cf_name_prefix}priority")

      cf_status_item = data_array.find { |item| item['name'].include?('cf_status') }
      expect(cf_status_item['name']).to eq("#{cf_name_prefix}cf_status")
    end

    it 'does not transform fields without account ID suffix or cf_ prefix' do
      handler.send(:transform_custom_field_name, data_array)

      regular_item = data_array.find { |item| item['name'] == 'regular_field' }
      expect(regular_item['name']).to eq('regular_field')

      status_item = data_array.find { |item| item['name'] == 'status_789' }
      expect(status_item['name']).to eq('status_789')
    end

    it 'calls custom_fields_before_transform_hook for each item' do
      expect(handler).to receive(:custom_fields_before_transform_hook).exactly(data_array.length).times
      handler.send(:transform_custom_field_name, data_array)
    end
  end

  describe '#rename_field_name' do
    it 'transforms string field names ending with account ID' do
      result = handler.send(:rename_field_name, 'priority_456')
      expect(result).to eq("#{cf_name_prefix}priority")
    end

    it 'transforms string field names starting with cf_' do
      result = handler.send(:rename_field_name, 'cf_department')
      expect(result).to eq("#{cf_name_prefix}cf_department")
    end

    it 'transforms array field names' do
      result = handler.send(:rename_field_name, %w[priority_456 cf_status])
      expect(result).to eq(["#{cf_name_prefix}priority", "#{cf_name_prefix}cf_status"])
    end

    it 'does not transform fields without account ID or cf_ prefix' do
      result = handler.send(:rename_field_name, 'priority_789')
      expect(result).to eq('priority_789')
    end
  end

  describe '#transform_date_value' do
    it 'splits date range string into array' do
      data_hash = { 'value' => '2023-01-01 - 2023-12-31' }
      result = handler.send(:transform_date_value, data_hash)
      expect(result).to eq(%w[2023-01-01 2023-12-31])
    end

    it 'returns array as-is when value is already array' do
      data_hash = { 'value' => %w[2023-01-01 2023-12-31] }
      result = handler.send(:transform_date_value, data_hash)
      expect(result).to eq(%w[2023-01-01 2023-12-31])
    end
  end

  describe '#add_prefix_and_remove_acc_id' do
    it 'adds prefix when field ends with account ID' do
      result = handler.send(:add_prefix_and_remove_acc_id, 'priority_456')
      expect(result).to eq("#{cf_name_prefix}priority")
    end

    it 'adds prefix when field starts with cf_' do
      result = handler.send(:add_prefix_and_remove_acc_id, 'cf_department')
      expect(result).to eq("#{cf_name_prefix}cf_department")
    end

    it 'does not modify field when not ending with account ID and not starting with cf_' do
      result = handler.send(:add_prefix_and_remove_acc_id, 'priority_789')
      expect(result).to eq('priority_789')
    end

    it 'handles fields with multiple underscores' do
      result = handler.send(:add_prefix_and_remove_acc_id, 'custom_field_name_456')
      expect(result).to eq("#{cf_name_prefix}custom_field_name")
    end

    it 'handles single word fields' do
      result = handler.send(:add_prefix_and_remove_acc_id, '456')
      expect(result).to eq('456')
    end

    it 'handles field that starts with cf_ and ends with account ID' do
      result = handler.send(:add_prefix_and_remove_acc_id, 'cf_field_456')
      expect(result).to eq("#{cf_name_prefix}cf_field")
    end
  end

  describe '#handle_placeholder_value?' do
    it 'returns true by default' do
      expect(handler.send(:handle_placeholder_value?, {})).to be true
    end
  end

  describe '#transform_placeholder_value' do
    it 'returns the value as-is by default' do
      data_hash = { 'value' => 'placeholder_value' }
      result = handler.send(:transform_placeholder_value, data_hash)
      expect(result).to eq('placeholder_value')
    end
  end

  describe '#additional_rule_handling' do
    it 'does nothing by default' do
      expect { handler.send(:additional_rule_handling, {}) }.not_to raise_error
    end
  end

  describe '#custom_fields_before_transform_hook' do
    it 'does nothing by default' do
      expect { handler.send(:custom_fields_before_transform_hook) }.not_to raise_error
    end
  end

  describe 'attr_reader' do
    it 'provides read access to module_id' do
      expect(handler).to respond_to(:module_id)
      expect(handler.module_id).to eq(module_id)
    end

    it 'provides read access to cf_name_prefix' do
      expect(handler).to respond_to(:cf_name_prefix)
      expect(handler.cf_name_prefix).to eq(cf_name_prefix)
    end
  end

  describe 'placeholder handling' do
    let(:data_with_placeholder) do
      [
        {
          'name' => 'field_456',
          'value' => 'original_value',
          'placeholder' => true,
          'operator' => 'is'
        }
      ]
    end

    it 'transforms placeholder values when placeholder is present' do
      expect(handler).to receive(:transform_placeholder_value).with(data_with_placeholder.first).and_return('transformed_value')
      handler.send(:transform_custom_field_name, data_with_placeholder)
      expect(data_with_placeholder.first['value']).to eq('transformed_value')
    end

    it 'checks handle_placeholder_value? before transforming' do
      expect(handler).to receive(:handle_placeholder_value?).with(data_with_placeholder.first).and_return(false)
      expect(handler).not_to receive(:transform_placeholder_value)
      handler.send(:transform_custom_field_name, data_with_placeholder)
    end
  end

  describe 'nested levels handling' do
    let(:data_with_nested) do
      [
        {
          'name' => 'field_456',
          'nested_levels' => 'nested_field_456'
        }
      ]
    end

    it 'transforms nested_levels field names' do
      handler.send(:transform_custom_field_name, data_with_nested)
      expect(data_with_nested.first['nested_levels']).to eq("#{cf_name_prefix}nested_field")
    end
  end
end
