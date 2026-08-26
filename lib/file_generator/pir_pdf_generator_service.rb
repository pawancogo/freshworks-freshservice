# frozen_string_literal: true

module FileGenerator
  class PirPdfGeneratorService < PdfGeneratorService
    include Ticket::PostIncidentReport::ContentProvider

    private

    def fetch_pdf_content
      fetch_pir_content(@args[:entity_id])
    end
  end
end
