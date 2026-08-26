# frozen_string_literal: true

require 'pdf-reader'

module DocumentGenerator
  module Services
    # Extracts page dimensions (width, height, total_pages) from a PDF attachment
    # for use in e-signature placement and template layout.
    class PdfPageDimensionExtractor
      DIMENSIONS_UNKNOWN = { 'width' => nil, 'height' => nil }.freeze

      def self.extract_from_attachment(attachment)
        new.extract_from_attachment(attachment)
      end

      def extract_from_attachment(attachment)
        return nil if attachment.blank?

        # Verify it's a PDF
        unless pdf_file?(attachment)
          Rails.logger.warn("Attachment #{attachment.id} is not a PDF file")
          return nil
        end

        # Download PDF temporarily to extract dimensions
        result = nil
        Tempfile.create(['pdf_dimensions', '.pdf']) do |tmp_file|
          tmp_file.binmode
          begin
            CloudAdapter::Storage.download_object_to_disk(
              attachment.content.path,
              attachment.content.bucket_name,
              tmp_file.path
            )
            tmp_file.flush

            result = extract_from_pdf_file(tmp_file.path)
          rescue => e
            Result::ErrorHandler.call(e, silent: true, context: "PAGE_DIMENSION_EXTRACTOR download attachment_id:#{attachment.id}")
          end
        end
        result
      rescue => e
        Result::ErrorHandler.call(e, silent: true, context: "PAGE_DIMENSION_EXTRACTOR extract attachment_id:#{attachment&.id}")
        nil
      end

      private

      def pdf_file?(attachment)
        content_type = attachment.content_content_type.to_s.downcase
        file_name = attachment.content_file_name.to_s.downcase
        content_type.include?('pdf') || file_name.end_with?('.pdf')
      end

      def extract_from_pdf_file(pdf_path)
        page_dimensions = {}

        PDF::Reader.open(pdf_path) do |reader|
          pages = reader.pages
          index = 0
          while index < pages.size
            page = pages[index]
            page_number = (index + 1).to_s

            mediabox = page.attributes[:MediaBox] || page.attributes[:CropBox] || page.attributes[:ArtBox]

            if mediabox && mediabox.length >= 4
              width = (mediabox[2] - mediabox[0]).abs.round
              height = (mediabox[3] - mediabox[1]).abs.round

              page_dimensions[page_number] = {
                'width' => width,
                'height' => height
              }
            else
              Rails.logger.tagged('PAGE_DIMENSION_EXTRACTION') do
                Rails.logger.warn("Page #{page_number} missing MediaBox/CropBox/ArtBox; dimensions unknown (attachment may be non-standard or corrupted)")
              end
              page_dimensions[page_number] = DIMENSIONS_UNKNOWN.dup
            end
            index += 1
          end
        end

        {
          'total_pages' => page_dimensions.count,
          'page_dimensions' => page_dimensions
        }
      rescue PDF::Reader::MalformedPDFError => e
        Result::ErrorHandler.call(e, silent: true, context: 'PAGE_DIMENSION_EXTRACTOR malformed PDF')
        nil
      rescue => e
        Result::ErrorHandler.call(e, silent: true, context: 'PAGE_DIMENSION_EXTRACTOR parse PDF')
        nil
      end
    end
  end
end
