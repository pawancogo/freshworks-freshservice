# frozen_string_literal: true

require 'rails_helper'
RSpec.describe FileGenerator::PdfGeneratorService do
  let(:args) { { format: 'pdf', entity_id: 123, entity_type: 'pir' } } # Replace with actual arguments
  let(:pdf_generator_service) { described_class.new(args) }

  describe '#generate_content' do
    context 'when generating PDF content successfully' do
      it 'calls fetch_pdf_content and create_pdf methods' do
        allow(pdf_generator_service).to receive(:fetch_pdf_content).and_return('Sample PDF Content')

        allow(pdf_generator_service).to receive(:create_pdf).and_return('Sample PDF File')

        expect(pdf_generator_service.call).to eq('Sample PDF File')
      end

      it 'calls wickedpdf with correct parameters' do
        allow(pdf_generator_service).to receive(:fetch_pdf_content).and_return('Sample PDF Content')

        allow_any_instance_of(WickedPdf).to receive(:pdf_from_string).with(
          'Sample PDF Content',
          hash_including(
            encoding: 'utf8',
            page_width: '400mm',
            page_height: '571mm',
            footer: { right: '[page] of [topage]' }
          )
        ).and_return('Sample PDF File')

        pdf_generator_service.call
      end
    end

    context 'when an error occurs during PDF generation' do
      it 'handles exceptions and logs the error' do
        allow(pdf_generator_service).to receive(:fetch_pdf_content).and_return('Sample PDF Content')

        allow(pdf_generator_service).to receive(:create_pdf).and_raise(StandardError.new('PDF Generation Error'))

        expect(Rails.logger).to receive(:error).with(/Error while generating pdf using wickedpdf: PDF Generation Error/)

        expect(NewRelic::Agent).to receive(:notice_error).with(instance_of(StandardError))
        pdf_generator_service.call
      end
    end

    context 'when fetch_pdf_content is not implemented in a subclass' do
      it 'raises NotImplementedError' do
        pdf_generator_service = described_class.new(args.merge(entity_type: 'undefined'))

        expect { pdf_generator_service.call }.to raise_error(NotImplementedError, /Subclasses must implement fetch_pdf_content method/)
      end
    end
  end

  context 'when fetch_pdf_content is not implemented in a subclass' do
    it 'raises NotImplementedError' do
      pdf_generator_service = described_class.new(args.merge(entity_type: 'undefined'))

      expect { pdf_generator_service.call }.to raise_error(NotImplementedError, /Subclasses must implement fetch_pdf_content method/)
    end
  end
end
