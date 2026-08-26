# frozen_string_literal: true
require 'spec_helper'

RSpec.describe 'Va::Handlers::Expression' do
  let(:input) do
    {
      '90001' => {
        'meta' => {
          'status' => 'error triggered at login',
          'message' => 'Token expired or invalid.',
          'tags' => 'login,error,critical',
          'empty' => '',
          'nil_value' => nil
        }
      }
    }
  end

  let(:mock_class) do
    Class.new(Va::Handlers::Expression) do
      def initialize(value)
        @value = value
      end
      attr_reader :value
      def evaluation_value(evaluate_on_value)
        evaluate_on_value
      end
    end
  end

  context '#contains' do
    it 'returns true when substring is present' do
      evaluator = mock_class.new('Token')
      expect(evaluator.send(:contains, input['90001']['meta']['message'])).to be true
    end

    it 'returns false when substring is not present' do
      evaluator = mock_class.new('Success')
      expect(evaluator.send(:contains, input['90001']['meta']['message'])).to be false
    end

    it 'returns false when input is nil' do
      evaluator = mock_class.new('error')
      expect(evaluator.send(:contains, input['90001']['meta']['nil_value'])).to be false
    end
  end

  context '#does_not_contain' do
    it 'returns false when substring is present' do
      evaluator = mock_class.new('Token')
      expect(evaluator.send(:does_not_contain, input['90001']['meta']['message'])).to be false
    end

    it 'returns true when substring is not present' do
      evaluator = mock_class.new('Success')
      expect(evaluator.send(:does_not_contain, input['90001']['meta']['message'])).to be true
    end

    it 'returns true when input is nil' do
      evaluator = mock_class.new('error')
      expect(evaluator.send(:does_not_contain, input['90001']['meta']['nil_value'])).to be true
    end
  end

  context '#any_of' do
    it 'returns true when at least one value matches' do
      evaluator = mock_class.new(%w[expired success])
      expect(evaluator.send(:any_of, input['90001']['meta']['message'])).to be true
    end

    it 'returns false when no value matches' do
      evaluator = mock_class.new(%w[hello world])
      expect(evaluator.send(:any_of, input['90001']['meta']['message'])).to be false
    end

    it 'returns nil when input is nil' do
      evaluator = mock_class.new(%w[token expired])
      expect(evaluator.send(:any_of, input['90001']['meta']['nil_value'])).to be nil
    end
  end

  context '#none_of' do
    it 'returns false when at least one value matches' do
      evaluator = mock_class.new(%w[error warning])
      expect(evaluator.send(:none_of, input['90001']['meta']['tags'])).to be false
    end

    it 'returns true when none of the values match' do
      evaluator = mock_class.new(%w[ok fine passed])
      expect(evaluator.send(:none_of, input['90001']['meta']['tags'])).to be true
    end

    it 'returns true when input is nil' do
      evaluator = mock_class.new(%w[anything])
      expect(evaluator.send(:none_of, input['90001']['meta']['nil_value'])).to be true
    end

    it 'returns true when input is empty' do
      evaluator = mock_class.new(%w[anything])
      expect(evaluator.send(:none_of, input['90001']['meta']['empty'])).to be true
    end
  end
end
