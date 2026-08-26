# frozen_string_literal: true

require 'rails_helper'
RSpec.describe FileGenerator::PdfGeneratorFactory do
  describe 'get_generator_service' do
    context 'when fetching a PDF generator for supported entity type' do
      it 'returns PirPdfGeneratorService for entity_type "pir"' do
        args_pir = { entity_type: 'pir' }
        generator = described_class.get_generator_service(args_pir)
        expect(generator).to be_an_instance_of(FileGenerator::PirPdfGeneratorService)
      end
    end

    context 'when fetching a PDF generator for unsupported entity type' do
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
