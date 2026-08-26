# frozen_string_literal: true

require 'spec_helper'

RSpec.describe IntelligentAssignment::ServiceValidators::FindAgentValidator, type: :integration do
  subject(:validator) { described_class.new(payload: {}, path: path) }

  let(:module_type) { 'ticket' }
  let(:entity_ids) { [1, 2, 3] }
  let(:path) { "suggest-agents" }

  describe 'validations' do
    context 'when all parameters are valid' do
      it 'is valid' do
        expect(validator).to be_valid
        expect(validator.errors).to be_empty
      end
    end

    describe 'path validation' do
      context 'when path is nil' do
        let(:path) { nil }

        it 'is invalid' do
          expect(validator).not_to be_valid
          expect(validator.errors).to be_of_kind(:path, :datatype_mismatch)
        end
      end

      context 'when path is not a string' do
        let(:path) { false }

        it 'is invalid' do
          expect(validator).not_to be_valid
          expect(validator.errors).to be_of_kind(:path, :datatype_mismatch)
        end
      end

      context 'when path is string' do
        let(:path) { "suggest-agents" }

        it 'is valid' do
          expect(validator).to be_valid
          expect(validator.errors[:path]).to be_empty
        end
      end
    end
  end

  describe '#initialize' do
    it 'sets the attributes correctly' do
      expect(validator.payload).to eq({})
      expect(validator.path).to eq(path)
      expect(validator.error_options).to eq({})
    end
  end
end
