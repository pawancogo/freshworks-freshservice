# frozen_string_literal: true

require 'rails_helper'
RSpec.describe FileGenerator::PirPdfGeneratorService do
  let(:args) { { entity_id: 123 } }
  let(:pir_pdf_generator) { described_class.new(args) }

  describe '#fetch_pdf_content' do
    context 'when fetching PDF content for a Post-Incident Report' do
      it 'calls ContentProvider.fetch_pir_content to retrieve content' do
        allow_any_instance_of(Ticket::PostIncidentReport::ContentProvider).to receive(:fetch_pir_content).with(123).and_return('Sample PDF Content')

        pdf_content = pir_pdf_generator.send(:fetch_pdf_content)

        expect(pdf_content).to eq('Sample PDF Content')
      end
    end

    context 'when provided invalid entity ID' do
      it 'raises an error' do
        # Mock the ContentProvider.fetch_pir_content method to raise an error
        allow_any_instance_of(Ticket::PostIncidentReport::ContentProvider).to receive(:fetch_pir_content).with(123).and_raise(StandardError.new('Invalid entity ID'))

        expect { pir_pdf_generator.send(:fetch_pdf_content) }.to raise_error(StandardError, /Invalid entity ID/)
      end
    end
  end
end
