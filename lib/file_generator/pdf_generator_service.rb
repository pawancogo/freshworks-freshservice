# frozen_string_literal: true

module FileGenerator
  class PdfGeneratorService < ApplicationService
    def initialize(args)
      @args = args
    end

    def call
      generate_content
    end

    private

    def generate_content
      begin
        pdf_content = fetch_pdf_content
        create_pdf(pdf_content)
      rescue => e
        Rails.logger.error("Error while generating pdf using wickedpdf: #{e.message}, #{@args.inspect}")
        NewRelic::Agent.notice_error(e)
      end
    end

    def fetch_pdf_content
      raise NotImplementedError, 'Subclasses must implement fetch_pdf_content method'
    end

    def create_pdf(pdf_content)
      WickedPdf.new.pdf_from_string(pdf_content,
        encoding: 'utf8',
        page_width: '400mm',
        page_height: '571mm',
        footer: { right: '[page] of [topage]' } # to add page number
        )
    end
  end
end
