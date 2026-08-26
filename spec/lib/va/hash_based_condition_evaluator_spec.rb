# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Va::HashBasedConditionEvaluator, type: :unit do
  let(:rule_data) { { name: 'status', operator: 'is', value: 'open' } }
  let(:evaluate_on_type) { 'ticket' }

  before do
    # Mock RuleEngine::VaConfig to avoid dependency issues in tests
    allow(RuleEngine::VaConfig).to receive(:handler).and_return('RuleEngine::Handlers::RuleHandler')

    # Mock the handler creation to avoid complex dependency chains
    allow(Object).to receive(:const_get).with('RuleEngine::Handlers::RuleHandler', false).and_return(
      double('HandlerClass', new: double('Handler'))
    )
  end

  describe '.new' do
    context 'when initialized with rule data only' do
      subject { described_class.new(rule_data) }

      it 'creates a new instance' do
        expect(subject).to be_an_instance_of(described_class)
      end

      it 'sets the hash_evaluator attribute to true' do
        expect(subject.hash_evaluator).to eq(true)
      end

      it 'inherits attributes from parent class' do
        expect(subject.key).to eq('status')
        expect(subject.operator).to eq('is')
        expect(subject.evaluate_on_type).to be_nil
      end
    end

    context 'when initialized with rule data and evaluate_on_type' do
      subject { described_class.new(rule_data, evaluate_on_type) }

      it 'creates a new instance' do
        expect(subject).to be_an_instance_of(described_class)
      end

      it 'sets the hash_evaluator attribute to true' do
        expect(subject.hash_evaluator).to eq(true)
      end

      it 'sets the evaluate_on_type' do
        expect(subject.evaluate_on_type).to eq(evaluate_on_type)
      end

      it 'inherits attributes from parent class' do
        expect(subject.key).to eq('status')
        expect(subject.operator).to eq('is')
      end
    end

    context 'when initialized with action_performed in rule data' do
      let(:rule_with_action) do
        {
          name: 'priority',
          operator: 'is_not',
          value: 'high',
          action_performed: { action: 'created', entity: 'Ticket' }
        }
      end

      subject { described_class.new(rule_with_action, evaluate_on_type) }

      it 'sets the action_performed attribute' do
        expect(subject.action_performed).to eq({ action: 'created', entity: 'Ticket' })
      end

      it 'maintains the hash_evaluator flag' do
        expect(subject.hash_evaluator).to eq(true)
      end
    end
  end

  describe '#hash_evaluator' do
    subject { described_class.new(rule_data) }

    it 'is a reader method' do
      expect(subject).to respond_to(:hash_evaluator)
    end

    it 'returns true' do
      expect(subject.hash_evaluator).to eq(true)
    end

    it 'is read-only' do
      expect(subject).not_to respond_to(:hash_evaluator=)
    end
  end

  describe 'inheritance from RuleEngine::Condition' do
    subject { described_class.new(rule_data, evaluate_on_type) }

    it 'inherits from RuleEngine::Condition' do
      expect(subject).to be_a(RuleEngine::Condition)
    end

    it 'has access to parent class attributes' do
      expect(subject).to respond_to(:handler)
      expect(subject).to respond_to(:key)
      expect(subject).to respond_to(:operator)
      expect(subject).to respond_to(:action_performed)
      expect(subject).to respond_to(:evaluate_on_type)
    end

    it 'has access to parent class methods' do
      expect(subject).to respond_to(:matches)
    end
  end

  describe '#matches' do
    let(:mock_handler) { double('Handler') }
    let(:evaluate_on) { double('EvaluateOn') }

    subject { described_class.new(rule_data, evaluate_on_type) }

    before do
      allow(Object).to receive(:const_get).with('RuleEngine::Handlers::RuleHandler', false).and_return(
        double('HandlerClass', new: mock_handler)
      )
    end

    context 'when called without actions' do
      it 'delegates to handler.matches' do
        expect(mock_handler).to receive(:matches).with(evaluate_on).and_return(true)

        result = subject.matches(evaluate_on)
        expect(result).to eq(true)
      end
    end

    context 'when called with actions' do
      let(:actions) { ['created'] }
      let(:rule_with_action) do
        {
          name: 'status',
          operator: 'is',
          value: 'open',
          action_performed: { action: 'created', entity: 'TestClass' }
        }
      end

      subject { described_class.new(rule_with_action, evaluate_on_type) }

      before do
        allow(evaluate_on).to receive(:class).and_return(double('Class', name: 'TestClass'))
      end

      it 'checks action matches before delegating to handler' do
        expect(mock_handler).to receive(:matches).with(evaluate_on).and_return(true)

        result = subject.matches(evaluate_on, actions)
        expect(result).to eq(true)
      end

      context 'when actions do not match' do
        let(:actions) { ['updated'] }

        it 'does not call handler.matches' do
          expect(mock_handler).not_to receive(:matches)

          result = subject.matches(evaluate_on, actions)
          expect(result).to be_nil
        end
      end
    end
  end

  describe 'distinguishing characteristics' do
    let(:regular_condition) { RuleEngine::Condition.new(rule_data, evaluate_on_type) }
    let(:hash_based_condition) { described_class.new(rule_data, evaluate_on_type) }

    it 'has hash_evaluator attribute while parent class does not' do
      expect(hash_based_condition.hash_evaluator).to eq(true)
      expect(regular_condition).not_to respond_to(:hash_evaluator)
    end

    it 'shares the same interface as parent class' do
      common_methods = [:handler, :key, :operator, :action_performed, :evaluate_on_type, :matches]

      common_methods.each do |method|
        expect(hash_based_condition).to respond_to(method)
        expect(regular_condition).to respond_to(method)
      end
    end
  end

  describe 'edge cases' do
    context 'when rule data is minimal' do
      let(:minimal_rule) { { name: 'test' } }

      subject { described_class.new(minimal_rule) }

      it 'handles missing operator and value gracefully' do
        expect(subject.key).to eq('test')
        expect(subject.operator).to be_nil
        expect(subject.hash_evaluator).to eq(true)
      end
    end

    context 'when rule data has symbolic keys' do
      let(:symbolic_rule) { { name: :status, operator: :is, value: :open } }

      subject { described_class.new(symbolic_rule) }

      it 'handles symbolic keys correctly' do
        expect(subject.key).to eq(:status)
        expect(subject.operator).to eq(:is)
        expect(subject.hash_evaluator).to eq(true)
      end
    end
  end
end
