# frozen_string_literal: true
require 'spec_helper'

RSpec.describe 'Va::Handlers::Orchestration' do
  let(:input) do
    {
      '70001' => {
        'meta' => {
          'status_code' => 400,
          'system_message' => '{"status":{"error":true,"code":401,"type":"Unauthorized","message":"Authentication Failure"}}',
          'status' => 'completed_with_errors',
          'success' => false
        },
        'node_label_id' => 'A1'
      }
    }
  end

  let(:mock_class) do
    Class.new(Va::Handlers::Orchestration) do
      def initialize(value)
        @value = value
      end
      attr_reader :value
      def evaluation_value(evaluate_on_value)
        evaluate_on_value
      end
    end
  end

  context '#contains and does_not_contain' do
    it 'returns true if input contains "false"' do
      evaluator = mock_class.new('false')
      result = evaluator.send(:contains, input['70001']['meta']['success'])
      expect(result).to be true
    end

    it 'returns false if input does not contain "true"' do
      evaluator = mock_class.new('true')
      result = evaluator.send(:contains, input['70001']['meta']['success'])
      expect(result).to be false
    end

    it 'returns true if the evaluate_on_value is not contains in input"' do
      evaluator = mock_class.new('true')
      result = evaluator.send(:does_not_contain, input['70001']['meta']['success'])
      expect(result).to be true
    end
  end

  context '#any_of and none_of' do
    it 'returns true if the value which is passing as value to any_of method is matched' do
      evaluator = mock_class.new(%w[false true success])
      result = evaluator.send(:any_of, input['70001']['meta']['success'].to_s)
      expect(result).to be true
    end

    it 'returns false if no keywords match' do
      evaluator = mock_class.new(%w[none success])
      result = evaluator.send(:any_of, input['70001']['meta']['success'].to_s)
      expect(result).to be false
    end

    it 'Getting back if the evaluate_on_value is empty' do
      evaluator = mock_class.new('true')
      result = evaluator.send(:any_of, nil)
      expect(result).to be nil
    end

    it 'return true if the value is not present in input data' do
      evaluator = mock_class.new(%w[none success])
      result = evaluator.send(:none_of, input['70001']['meta']['success'].to_s)
      expect(result).to be true
    end
  end

  context '#starts_with and ends_with' do
    it 'returns true if evaluate_on_value starts with input value' do
      evaluator = mock_class.new('false')
      result = evaluator.send(:starts_with, input['70001']['meta']['success'])
      expect(result).to be true
    end

    it 'returns true if evaluate_on_value ends with input value"' do
      evaluator = mock_class.new('false')
      result = evaluator.send(:ends_with, input['70001']['meta']['success'])
      expect(result).to be true
    end
  end
end
