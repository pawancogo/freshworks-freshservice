# frozen_string_literal: true
require 'spec_helper'

RSpec.describe 'Va::Handlers::Webrequest' do
  let(:input) do
    {
      '80001' => {
        'meta' => {
          'response_status' => 'unauthorized access attempt',
          'error_message' => 'Invalid API key or session expired.',
          'tags' => 'api,security,unauthorized',
          'empty_field' => '',
          'nil_field' => nil
        }
      }
    }
  end

  let(:mock_class) do
    Class.new(Va::Handlers::Webrequest) do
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
      evaluator = mock_class.new('unauthorized')
      expect(evaluator.send(:contains, input['80001']['meta']['response_status'])).to be true
    end

    it 'returns false when substring is not present' do
      evaluator = mock_class.new('granted')
      expect(evaluator.send(:contains, input['80001']['meta']['response_status'])).to be false
    end

    it 'returns false when input is nil' do
      evaluator = mock_class.new('unauthorized')
      expect(evaluator.send(:contains, input['80001']['meta']['nil_field'])).to be false
    end
  end

  context '#does_not_contain' do
    it 'returns false when substring is present' do
      evaluator = mock_class.new('Invalid')
      expect(evaluator.send(:does_not_contain, input['80001']['meta']['error_message'])).to be false
    end

    it 'returns true when substring is not present' do
      evaluator = mock_class.new('granted')
      expect(evaluator.send(:does_not_contain, input['80001']['meta']['error_message'])).to be true
    end

    it 'returns true when input is nil' do
      evaluator = mock_class.new('unauthorized')
      expect(evaluator.send(:does_not_contain, input['80001']['meta']['nil_field'])).to be true
    end
  end

  context '#any_of' do
    it 'returns true when one of the values matches the input' do
      evaluator = mock_class.new(%w[expired success])
      expect(evaluator.send(:any_of, input['80001']['meta']['error_message'])).to be true
    end

    it 'returns false when none of the values match' do
      evaluator = mock_class.new(%w[passed valid])
      expect(evaluator.send(:any_of, input['80001']['meta']['error_message'])).to be false
    end

    it 'returns nil when input is nil' do
      evaluator = mock_class.new(%w[error])
      expect(evaluator.send(:any_of, input['80001']['meta']['nil_field'])).to be nil
    end
  end

  context '#none_of' do
    it 'returns false when at least one value matches' do
      evaluator = mock_class.new(%w[unauthorized success])
      expect(evaluator.send(:none_of, input['80001']['meta']['tags'])).to be false
    end

    it 'returns true when none of the values match' do
      evaluator = mock_class.new(%w[ok fine clean])
      expect(evaluator.send(:none_of, input['80001']['meta']['tags'])).to be true
    end

    it 'returns true when input is nil' do
      evaluator = mock_class.new(%w[something])
      expect(evaluator.send(:none_of, input['80001']['meta']['nil_field'])).to be true
    end

    it 'returns true when input is empty' do
      evaluator = mock_class.new(%w[something])
      expect(evaluator.send(:none_of, input['80001']['meta']['empty_field'])).to be true
    end
  end
end
