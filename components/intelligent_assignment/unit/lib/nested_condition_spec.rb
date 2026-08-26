# frozen_string_literal: true

# # Create the RuleEngine module and its nested class before loading the class
# module RuleEngine
#   class NestedCondition
#   end
# end

# require_relative '../../lib/intelligent_assignment/nested_condition.rb'

# RSpec.describe IntelligentAssignment::NestedCondition, type: :unit do
#   let(:nested_condition) { described_class.new }
#   let(:evaluate_on) { double('EvaluateOn') }
#   let(:requester) { double('Requester') }

#   describe '#custom_eval' do
#     context 'when key is :ticket' do
#       let(:key) { :ticket }
#       it('returns the evaluate_on object directly') { expect(nested_condition.custom_eval(evaluate_on, key)).to eq(evaluate_on) }
#       it('converts string key to symbol') { expect(nested_condition.custom_eval(evaluate_on, 'ticket')).to eq(evaluate_on) }
#       it('works with uppercase string key (falls back to evaluate_on)') { expect(nested_condition.custom_eval(evaluate_on, 'TICKET')).to eq(evaluate_on) }
#     end

#     context 'when key is :requester' do
#       let(:key) { :requester }
#       before { allow(evaluate_on).to receive(:requester).and_return(requester) }

#       it('returns the requester from evaluate_on') { expect(nested_condition.custom_eval(evaluate_on, key)).to eq(requester) }
#       it('converts string key to symbol') { expect(nested_condition.custom_eval(evaluate_on, 'requester')).to eq(requester) }
#       it('works with uppercase string key (falls back to evaluate_on)') { expect(nested_condition.custom_eval(evaluate_on, 'REQUESTER')).to eq(evaluate_on) }
#       it('calls requester method on evaluate_on') { expect(evaluate_on).to receive(:requester).and_return(requester); nested_condition.custom_eval(evaluate_on, key) }
#     end

#     context 'when key is any other value' do
#       let(:key) { :other_key }
#       it('returns the evaluate_on object directly') { expect(nested_condition.custom_eval(evaluate_on, key)).to eq(evaluate_on) }
#       it('converts string key to symbol') { expect(nested_condition.custom_eval(evaluate_on, 'other_key')).to eq(evaluate_on) }
#       it('raises NoMethodError for nil key') { expect { nested_condition.custom_eval(evaluate_on, nil) }.to raise_error(NoMethodError) }
#       it('raises NoMethodError for numeric key') { expect { nested_condition.custom_eval(evaluate_on, 123) }.to raise_error(NoMethodError) }
#     end

#     context 'when evaluate_on is nil' do
#       let(:evaluate_on) { nil }
#       it('returns nil for :ticket key') { expect(nested_condition.custom_eval(evaluate_on, :ticket)).to be_nil }
#       it('raises NoMethodError for :requester key') { expect { nested_condition.custom_eval(evaluate_on, :requester) }.to raise_error(NoMethodError) }
#       it('returns nil for other keys') { expect(nested_condition.custom_eval(evaluate_on, :other_key)).to be_nil }
#     end

#     context 'when evaluate_on does not respond to requester' do
#       let(:evaluate_on) { double('EvaluateOn') }
#       before { allow(evaluate_on).to receive(:requester).and_raise(NoMethodError) }
#       it('raises NoMethodError for :requester key') { expect { nested_condition.custom_eval(evaluate_on, :requester) }.to raise_error(NoMethodError) }
#       it('still works for :ticket key') { expect(nested_condition.custom_eval(evaluate_on, :ticket)).to eq(evaluate_on) }
#       it('still works for other keys') { expect(nested_condition.custom_eval(evaluate_on, :other_key)).to eq(evaluate_on) }
#     end

#     context 'when evaluate_on.requester returns nil' do
#       let(:requester) { nil }
#       before { allow(evaluate_on).to receive(:requester).and_return(requester) }

#       it('returns nil for :requester key') { expect(nested_condition.custom_eval(evaluate_on, :requester)).to be_nil }
#     end

#     context 'when evaluate_on.requester returns a different object' do
#       let(:different_requester) { double('DifferentRequester') }
#       before { allow(evaluate_on).to receive(:requester).and_return(different_requester) }
#       it('returns the different requester object') { expect(nested_condition.custom_eval(evaluate_on, :requester)).to eq(different_requester) }
#     end

#     context 'edge cases' do
#       before { allow(evaluate_on).to receive(:requester).and_return(requester) }

#       it('handles symbol keys correctly') { expect(nested_condition.custom_eval(evaluate_on, :ticket)).to eq(evaluate_on) }
#       it('handles string keys correctly') { expect(nested_condition.custom_eval(evaluate_on, 'ticket')).to eq(evaluate_on) }
#       it('handles mixed case string keys (falls back to evaluate_on)') { expect(nested_condition.custom_eval(evaluate_on, 'Ticket')).to eq(evaluate_on) }
#       it('handles whitespace in string keys (falls back to evaluate_on)') { expect(nested_condition.custom_eval(evaluate_on, ' ticket ')).to eq(evaluate_on) }
#     end

#   end

#   describe 'inheritance and method availability' do
#     it('inherits from RuleEngine::NestedCondition') { expect(described_class.superclass).to eq(RuleEngine::NestedCondition) }
#     it('responds to custom_eval method') { expect(nested_condition).to respond_to(:custom_eval) }
#     it('has custom_eval as a public method') { expect(described_class.public_method_defined?(:custom_eval)).to be true }
#   end

#   describe 'method signature' do
#     it('accepts two parameters') { expect(described_class.instance_method(:custom_eval).arity).to eq(2) }
#     it('accepts evaluate_on and key parameters') { expect { nested_condition.custom_eval(evaluate_on, :ticket) }.not_to raise_error }
#   end
# end
