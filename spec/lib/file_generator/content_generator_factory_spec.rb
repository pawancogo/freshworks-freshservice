# frozen_string_literal: true

require 'rails_helper'
RSpec.describe FileGenerator::ContentGeneratorFactory do
  describe 'get_generator_service' do
    context 'when fetching a generator' do
      it 'returns the appropriate generator class for PDF' do
        args_pdf = { entity_type: 'pir' }
        generator = described_class.get_generator_service(args_pdf)
        expect(generator).to be_an_instance_of(FileGenerator::PirContentGeneratorService)
      end

      it 'when the entity_type is pir_template' do
        args_pdf = { entity_type: 'pir_template' }
        generator = described_class.get_generator_service(args_pdf)
        expect(generator).to be_an_instance_of(FileGenerator::PirTemplateGeneratorService)
      end
    end

    context 'when fetching an unsupported generator type' do
      it 'raises ArgumentError for an invalid entity type' do
        args_invalid = { entity_type: 'invalid' }
        expect { described_class.get_generator_service(args_invalid) }.to raise_error(ArgumentError, /Unsupported generator type/)
      end

      it 'raises ArgumentError for missing entity type' do
        args_missing = {}
        expect { described_class.get_generator_service(args_missing) }.to raise_error(ArgumentError, /Unsupported generator type/)
      end
    end
  end
end
