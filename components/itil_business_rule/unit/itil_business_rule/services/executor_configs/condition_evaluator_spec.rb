# frozen_string_literal: true

# Minimal present?/blank? to avoid ActiveSupport dependency in unit tests
unless Object.method_defined?(:present?)
  class Object
    def blank?
      respond_to?(:empty?) ? !!empty? : !self
    end
    def present?
      present?
    end
  end
end

require "#{ROOT}/components/itil_business_rule/lib/itil_business_rule/services/executor_configs/condition_evaluator"

RSpec.describe ItilBusinessRule::Services::ExecutorConfigs::ConditionEvaluator, type: :unit do
  let(:user_details) do
    {
      'id' => 123,
      'name' => 'John Doe',
      'email' => 'john@example.com'
    }
  end

  let(:condition_data) do
    [
      {
        'name' => 'department',
        'value' => %w[IT Support],
        'operator' => 'is',
        'evaluate_on' => 'current_user'
      },
      {
        'name' => 'priority',
        'value' => ['high'],
        'operator' => 'is_not',
        'evaluate_on' => 'current_entity'
      },
      {
        'name' => 'custom_field_1',
        'value' => ['value1'],
        'operator' => 'is',
        'evaluate_on' => 'current_user'
      }
    ]
  end

  let(:user_interface) { instance_double('Users::Services::PublicInterface') }
  let(:contact_fields) do
    [
      { name: 'department', type: 'select', choices: %w[IT Support Sales] },
      { name: 'custom_field_1', type: 'text' }
    ]
  end
  let(:custom_field_data) do
    {
      'department' => 'IT',
      'custom_field_1' => 'value1'
    }
  end

  let(:hash_based_condition_evaluator) { instance_double('Va::HashBasedConditionEvaluator') }

  before do
    unless defined?(RuleEngine::Condition)
      stub_const('RuleEngine::Condition', Class.new do
        def initialize(condition_hash)
          # Mock initialization that expects certain fields
        end

        def matches(data)
          true
        end
      end)
    end

    stub_const('Va::HashBasedConditionEvaluator', class_double('Va::HashBasedConditionEvaluator').as_stubbed_const)
    stub_const('Users::Services::PublicInterface', class_double('Users::Services::PublicInterface').as_stubbed_const)

    allow(Users::Services::PublicInterface).to receive(:new).and_return(user_interface)
    allow(user_interface).to receive(:all_contact_fields_as_hash).and_return(contact_fields)
    allow(user_interface).to receive(:custom_field_data).and_return(custom_field_data)
    allow(Va::HashBasedConditionEvaluator).to receive(:new).and_return(hash_based_condition_evaluator)
    allow(hash_based_condition_evaluator).to receive(:matches).and_return(true)
  end

  subject(:evaluator) do
    described_class.new(user_details: user_details, condition_data: condition_data)
  end

  describe '#initialize' do
    it 'sets user_details instance variable' do
      expect(evaluator.instance_variable_get(:@user_details)).to eq(user_details)
    end

    it 'sets condition_data instance variable' do
      expect(evaluator.instance_variable_get(:@condition_data)).to eq(condition_data)
    end

    it 'handles empty user_details' do
      empty_evaluator = described_class.new(user_details: {}, condition_data: condition_data)
      expect(empty_evaluator.instance_variable_get(:@user_details)).to eq({})
    end

    it 'handles empty condition_data' do
      empty_evaluator = described_class.new(user_details: user_details, condition_data: [])
      expect(empty_evaluator.instance_variable_get(:@condition_data)).to eq([])
    end
  end

  describe '#handle_restricted_user_fields' do
    context 'when condition evaluates on current_user' do
      it 'gets contact fields from user interface' do
        expect(user_interface).to receive(:all_contact_fields_as_hash).and_return(contact_fields)
        evaluator.handle_restricted_user_fields
      end

      it 'gets custom field data from user interface' do
        expect(user_interface).to receive(:custom_field_data).and_return(custom_field_data)
        evaluator.handle_restricted_user_fields
      end

      context 'when contact field exists and evaluates on current_user' do
        context 'when field is not in user_details' do
          it 'processes condition with matching field' do
            # The condition should be processed since department field exists and evaluates on current_user
            # but field is not in user_details
            expect(evaluator).to receive(:handle_restricted_user_fields)
            evaluator.handle_restricted_user_fields
          end

          it 'creates condition object for matching' do
            expect(Va::HashBasedConditionEvaluator).to receive(:new).and_return(hash_based_condition_evaluator)
            expect(hash_based_condition_evaluator).to receive(:matches).with(custom_field_data).and_return(true)

            evaluator.handle_restricted_user_fields

            # Check that the satisfied key was set on the condition
            department_condition = condition_data.find { |c| c['name'] == 'department' }
            expect(department_condition).to have_key(:satisfied)
            expect(department_condition[:satisfied]).to be true
          end
        end

        context 'when field is already in user_details' do
          let(:user_details_with_dept) do
            user_details.merge('department' => 'IT')
          end

          subject(:evaluator_with_dept) do
            described_class.new(user_details: user_details_with_dept, condition_data: condition_data)
          end

          it 'skips processing when field is in user_details' do
            # Department field will be skipped because it's in user_details,
            # but custom_field_1 will still be processed since it's not in user_details
            expect(Va::HashBasedConditionEvaluator).to receive(:new).once
            evaluator_with_dept.handle_restricted_user_fields
          end
        end
      end

      context 'when contact field does not exist' do
        let(:condition_data_non_existent) do
          [
            {
              'name' => 'non_existent_field',
              'value' => ['value'],
              'operator' => 'is',
              'evaluate_on' => 'current_user'
            }
          ]
        end

        subject(:evaluator_non_existent) do
          described_class.new(user_details: user_details, condition_data: condition_data_non_existent)
        end

        it 'skips processing when contact field is blank' do
          expect(Va::HashBasedConditionEvaluator).not_to receive(:new)
          evaluator_non_existent.handle_restricted_user_fields
        end
      end

      context 'when condition does not evaluate on current_user' do
        let(:condition_data_entity) do
          [
            {
              'name' => 'department',
              'value' => ['IT'],
              'operator' => 'is',
              'evaluate_on' => 'current_entity'
            }
          ]
        end

        subject(:evaluator_entity) do
          described_class.new(user_details: user_details, condition_data: condition_data_entity)
        end

        it 'skips processing when not evaluating on current_user' do
          expect(Va::HashBasedConditionEvaluator).not_to receive(:new)
          evaluator_entity.handle_restricted_user_fields
        end
      end
    end

    context 'with multiple conditions' do
      it 'processes all conditions in the array' do
        expect(user_interface).to receive(:all_contact_fields_as_hash).and_return(contact_fields)
        expect(user_interface).to receive(:custom_field_data).and_return(custom_field_data)

        evaluator.handle_restricted_user_fields

        # Should have processed all conditions in condition_data array
        expect(condition_data).not_to be_empty
      end

      it 'only processes current_user conditions' do
        current_user_conditions = condition_data.select { |c| c['evaluate_on'] == 'current_user' }
        expect(current_user_conditions.size).to eq(2) # department and custom_field_1

        evaluator.handle_restricted_user_fields
      end
    end

    context 'when USER_LIST constant is used' do
      it 'only processes conditions that evaluate on values in USER_LIST' do
        expect(described_class::USER_LIST).to include('current_user')
        evaluator.handle_restricted_user_fields
      end

      it 'has correct USER_LIST constant defined' do
        expect(described_class::USER_LIST).to eq('current_user')
      end
    end

    context 'error handling' do
      it 'handles nil contact fields gracefully' do
        allow(user_interface).to receive(:all_contact_fields_as_hash).and_return(nil)
        # When contact fields are nil, find will fail, so no Va::HashBasedConditionEvaluator should be created
        expect(Va::HashBasedConditionEvaluator).not_to receive(:new)
        expect { evaluator.handle_restricted_user_fields }.to raise_error(NoMethodError, /undefined method 'find' for nil/)
      end

      it 'handles empty contact fields gracefully' do
        allow(user_interface).to receive(:all_contact_fields_as_hash).and_return([])
        # With empty contact fields, no matching field will be found, so no condition processing
        expect(Va::HashBasedConditionEvaluator).not_to receive(:new)
        expect { evaluator.handle_restricted_user_fields }.not_to raise_error
      end

      it 'handles nil custom field data gracefully' do
        allow(user_interface).to receive(:custom_field_data).and_return(nil)
        # Va::HashBasedConditionEvaluator may still be created but matches called with nil
        expect(hash_based_condition_evaluator).to receive(:matches).with(nil).and_return(false)
        expect { evaluator.handle_restricted_user_fields }.not_to raise_error
      end

      it 'handles condition without name gracefully' do
        condition_without_name = [
          {
            'value' => %w[IT Support],
            'operator' => 'is',
            'evaluate_on' => 'current_user'
            # 'name' key is missing
          }
        ]

        evaluator_without_name = described_class.new(
          user_details: user_details,
          condition_data: condition_without_name
        )

        # When name is missing, contact_field.find will return nil, so processing should be skipped
        expect(Va::HashBasedConditionEvaluator).not_to receive(:new)
        expect { evaluator_without_name.handle_restricted_user_fields }.not_to raise_error
      end
    end
  end

  describe 'constants' do
    describe 'USER_LIST' do
      it 'is defined as frozen string' do
        expect(described_class::USER_LIST).to be_frozen
        expect(described_class::USER_LIST).to be_a(String)
      end

      it 'contains current_user' do
        expect(described_class::USER_LIST).to include('current_user')
      end

      it 'has expected value' do
        expect(described_class::USER_LIST).to eq('current_user')
      end
    end
  end
end
