# frozen_string_literal: true
require 'spec_helper'
require_relative '../../spec_helper'

module MultiLingual
  RSpec.describe BaseTranslation do

    describe '#translated_values' do
      context 'when translation_context is valid' do
        before do
          allow_any_instance_of(BaseTranslation).to receive(:set_translation_context).and_return(true)
          allow_any_instance_of(BaseTranslation).to receive(:translation_context).and_return(double(translated_values: 'some_value'))
          allow_any_instance_of(BaseTranslation).to receive(:valid_translation_context?).and_return(true)
        end

        it 'returns the translated values from the context' do
          base_translation = described_class.new(entity_type: 'test_entity')
          expect(base_translation.translated_values).to eq('some_value')
        end
      end

      context 'when translation_context is invalid' do
        before do
          allow_any_instance_of(BaseTranslation).to receive(:set_translation_context).and_return(true)
          allow_any_instance_of(BaseTranslation).to receive(:valid_translation_context?).and_return(false)
        end

        it 'should raise ActiveRecord::RecordNotFound if translated_values not found' do
          base_translation = described_class.new(entity_type: 'test_entity')
          expect { base_translation.translated_values }.to raise_error(ActiveRecord::RecordNotFound)
        end
      end
    end

    # adding this comment since vc_string_01, vc_string_02 are existing column names
    # rubocop:disable Cop/CopDisableFinder, Naming/VariableNumber
    describe '#string_column01' do
      context 'when translation_context is valid' do
        before do
          allow_any_instance_of(BaseTranslation).to receive(:set_translation_context).and_return(true)
          allow_any_instance_of(BaseTranslation).to receive(:translation_context).and_return(double(vc_string_01: 'string_01_value'))
          allow_any_instance_of(BaseTranslation).to receive(:valid_translation_context?).and_return(true)
        end

        it 'returns vc_string_01' do
          base_translation = described_class.new(entity_type: 'test_entity')
          expect(base_translation.string_column01).to eq('string_01_value')
        end
      end

      context 'when translation_context is invalid' do
        before do
          allow_any_instance_of(BaseTranslation).to receive(:set_translation_context).and_return(nil)
          allow_any_instance_of(BaseTranslation).to receive(:valid_translation_context?).and_return(false)
        end

        it 'raises ActiveRecord::RecordNotFound' do
          base_translation = described_class.new(entity_type: 'test_entity')
          expect { base_translation.string_column01 }.to raise_error(ActiveRecord::RecordNotFound)
        end
      end
    end

    describe '#string_column02' do
      context 'when translation_context is valid' do
        before do
          allow_any_instance_of(BaseTranslation).to receive(:set_translation_context).and_return(true)
          allow_any_instance_of(BaseTranslation).to receive(:translation_context).and_return(double(vc_string_02: 'string_02_value'))
          allow_any_instance_of(BaseTranslation).to receive(:valid_translation_context?).and_return(true)
        end

        it 'returns vc_string_02' do
          base_translation = described_class.new(entity_type: 'test_entity')
          expect(base_translation.string_column02).to eq('string_02_value')
        end
      end

      context 'when translation_context is invalid' do
        before do
          allow_any_instance_of(BaseTranslation).to receive(:set_translation_context).and_return(nil)
          allow_any_instance_of(BaseTranslation).to receive(:valid_translation_context?).and_return(false)
        end

        it 'raises ActiveRecord::RecordNotFound' do
          base_translation = described_class.new(entity_type: 'test_entity')
          expect { base_translation.string_column02 }.to raise_error(ActiveRecord::RecordNotFound)
        end
      end
    end
    # rubocop:enable Cop/CopDisableFinder, Naming/VariableNumber

    describe '#set_translation_context' do
      it 'raises NotImplementedError if method is not defined' do
        class DummyEntityTranslation < ::MultiLingual::BaseTranslation
        end
        expect { DummyEntityTranslation.new(entity_type: 'test_entity') }.to raise_error(NotImplementedError, 'This method must be implemented by subclasses')
      end
    end
  end
end
