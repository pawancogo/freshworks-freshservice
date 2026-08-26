# frozen_string_literal: true

require_relative '../../../spec_helper'
require_relative '../../../document_generator_helper.rb'

RSpec.describe DocumentGenerator::Services::PdfPageDimensionExtractor, type: :unit do
  describe '.extract_from_attachment' do
    it 'delegates to instance #extract_from_attachment' do
      attachment = double('Attachment')
      instance = instance_double(described_class, extract_from_attachment: { 'total_pages' => 1 })
      allow(described_class).to receive(:new).and_return(instance)

      described_class.extract_from_attachment(attachment)

      expect(instance).to have_received(:extract_from_attachment).with(attachment)
    end
  end

  describe '#extract_from_attachment' do
    it 'returns nil when attachment is nil' do
      expect(described_class.new.extract_from_attachment(nil)).to be_nil
    end

    it 'returns nil when attachment is blank' do
      attachment = double('Attachment', blank?: true, present?: false, id: 1)
      expect(described_class.new.extract_from_attachment(attachment)).to be_nil
    end

    context 'when attachment is not a PDF' do
      let(:attachment) do
        double(
          'Attachment',
          present?: true,
          id: 42,
          content_content_type: 'application/docx',
          content_file_name: 'document.docx'
        )
      end

      it 'returns nil and logs warning' do
        allow(Rails.logger).to receive(:warn).with('Attachment 42 is not a PDF file')

        result = described_class.new.extract_from_attachment(attachment)

        expect(result).to be_nil
        expect(Rails.logger).to have_received(:warn).with('Attachment 42 is not a PDF file')
      end
    end

    context 'when attachment is a PDF by content_type' do
      let(:attachment) do
        double(
          'Attachment',
          present?: true,
          id: 1,
          content_content_type: 'application/pdf',
          content_file_name: 'doc.pdf',
          content: double(path: 's3/path', bucket_name: 'bucket')
        )
      end

      it 'downloads and extracts dimensions when extract_from_pdf_file returns data' do
        page_layout = { 'total_pages' => 1, 'page_dimensions' => { '1' => { 'width' => 612, 'height' => 792 } } }
        extractor = described_class.new
        allow(CloudAdapter::Storage).to receive(:download_object_to_disk)
        allow(extractor).to receive(:extract_from_pdf_file).and_return(page_layout)

        result = extractor.extract_from_attachment(attachment)

        expect(result).to eq(page_layout)
        expect(CloudAdapter::Storage).to have_received(:download_object_to_disk).with('s3/path', 'bucket', anything)
      end

      it 'calls Result::ErrorHandler when download raises' do
        error = StandardError.new('download failed')
        allow(CloudAdapter::Storage).to receive(:download_object_to_disk).and_raise(error)
        allow(Result::ErrorHandler).to receive(:call)

        result = described_class.new.extract_from_attachment(attachment)

        expect(result).to be_nil
        expect(Result::ErrorHandler).to have_received(:call).with(error, silent: true, context: "PAGE_DIMENSION_EXTRACTOR download attachment_id:1")
      end

      it 'calls Result::ErrorHandler when outer rescue catches' do
        allow(Tempfile).to receive(:create).and_raise(StandardError.new('disk full'))
        allow(Result::ErrorHandler).to receive(:call)

        result = described_class.new.extract_from_attachment(attachment)

        expect(result).to be_nil
        expect(Result::ErrorHandler).to have_received(:call).with(anything, silent: true, context: "PAGE_DIMENSION_EXTRACTOR extract attachment_id:1")
      end

      it 'calls Result::ErrorHandler when exception is raised in pdf_file? (outer rescue)' do
        allow(attachment).to receive(:content_content_type).and_raise(StandardError.new('access error'))
        allow(Result::ErrorHandler).to receive(:call)

        result = described_class.new.extract_from_attachment(attachment)

        expect(result).to be_nil
        expect(Result::ErrorHandler).to have_received(:call).with(
          instance_of(StandardError),
          silent: true,
          context: 'PAGE_DIMENSION_EXTRACTOR extract attachment_id:1'
        )
      end
    end

    context 'when attachment is a PDF by file_name only' do
      let(:attachment) do
        double(
          'Attachment',
          present?: true,
          id: 2,
          content_content_type: '',
          content_file_name: 'report.PDF',
          content: double(path: 'path', bucket_name: 'b')
        )
      end

      it 'treats as PDF and proceeds' do
        allow(CloudAdapter::Storage).to receive(:download_object_to_disk)
        allow_any_instance_of(described_class).to receive(:extract_from_pdf_file).and_return({ 'total_pages' => 1 })

        result = described_class.new.extract_from_attachment(attachment)

        expect(result).to eq('total_pages' => 1)
      end
    end
  end

  describe '#extract_from_pdf_file (via extract_from_attachment)' do
    let(:attachment) do
      double(
        'Attachment',
        present?: true,
        id: 1,
        content_content_type: 'application/pdf',
        content_file_name: 'file.pdf',
        content: double(path: 'p', bucket_name: 'b')
      )
    end

    it 'returns total_pages and page_dimensions with MediaBox' do
      page_double = double(attributes: { MediaBox: [0, 0, 612, 792] })
      reader_double = double(pages: [page_double])
      allow(CloudAdapter::Storage).to receive(:download_object_to_disk)
      allow(PDF::Reader).to receive(:open).and_yield(reader_double)

      result = described_class.new.extract_from_attachment(attachment)

      expect(result).to eq(
        'total_pages' => 1,
        'page_dimensions' => { '1' => { 'width' => 612, 'height' => 792 } }
      )
    end

    it 'uses CropBox when MediaBox is missing' do
      page_double = double(attributes: { CropBox: [0, 0, 595, 842] })
      reader_double = double(pages: [page_double])
      allow(CloudAdapter::Storage).to receive(:download_object_to_disk)
      allow(PDF::Reader).to receive(:open).and_yield(reader_double)

      result = described_class.new.extract_from_attachment(attachment)

      expect(result['page_dimensions']['1']).to eq('width' => 595, 'height' => 842)
    end

    it 'uses ArtBox when MediaBox and CropBox are missing' do
      page_double = double(attributes: { ArtBox: [10, 10, 602, 802] })
      reader_double = double(pages: [page_double])
      allow(CloudAdapter::Storage).to receive(:download_object_to_disk)
      allow(PDF::Reader).to receive(:open).and_yield(reader_double)

      result = described_class.new.extract_from_attachment(attachment)

      expect(result['page_dimensions']['1']).to eq('width' => 592, 'height' => 792)
    end

    it 'uses DIMENSIONS_UNKNOWN and logs when page has no MediaBox/CropBox/ArtBox' do
      page_double = double(attributes: {})
      reader_double = double(pages: [page_double])
      allow(CloudAdapter::Storage).to receive(:download_object_to_disk)
      allow(PDF::Reader).to receive(:open).and_yield(reader_double)
      allow(Rails.logger).to receive(:tagged).with('PAGE_DIMENSION_EXTRACTION').and_yield
      allow(Rails.logger).to receive(:warn)

      result = described_class.new.extract_from_attachment(attachment)

      expect(result['page_dimensions']['1']).to eq('width' => nil, 'height' => nil)
      expect(Rails.logger).to have_received(:tagged).with('PAGE_DIMENSION_EXTRACTION')
      expect(Rails.logger).to have_received(:warn).with(/Page 1 missing MediaBox/)
    end

    it 'returns nil and calls ErrorHandler on MalformedPDFError' do
      allow(CloudAdapter::Storage).to receive(:download_object_to_disk)
      allow(PDF::Reader).to receive(:open).and_raise(PDF::Reader::MalformedPDFError.new('corrupt'))
      allow(Result::ErrorHandler).to receive(:call)

      result = described_class.new.extract_from_attachment(attachment)

      expect(result).to be_nil
      expect(Result::ErrorHandler).to have_received(:call).with(anything, silent: true, context: 'PAGE_DIMENSION_EXTRACTOR malformed PDF')
    end

    it 'returns nil and calls ErrorHandler on generic error in parse' do
      allow(CloudAdapter::Storage).to receive(:download_object_to_disk)
      allow(PDF::Reader).to receive(:open).and_raise(StandardError.new('parse failed'))
      allow(Result::ErrorHandler).to receive(:call)

      result = described_class.new.extract_from_attachment(attachment)

      expect(result).to be_nil
      expect(Result::ErrorHandler).to have_received(:call).with(anything, silent: true, context: 'PAGE_DIMENSION_EXTRACTOR parse PDF')
    end

    it 'handles multiple pages and counts total_pages' do
      p1 = double(attributes: { MediaBox: [0, 0, 612, 792] })
      p2 = double(attributes: { MediaBox: [0, 0, 595, 842] })
      reader_double = double(pages: [p1, p2])
      allow(CloudAdapter::Storage).to receive(:download_object_to_disk)
      allow(PDF::Reader).to receive(:open).and_yield(reader_double)

      result = described_class.new.extract_from_attachment(attachment)

      expect(result['total_pages']).to eq(2)
      expect(result['page_dimensions'].keys).to eq(%w[1 2])
      expect(result['page_dimensions']['2']).to eq('width' => 595, 'height' => 842)
    end
  end

  describe 'DIMENSIONS_UNKNOWN' do
    it 'is a frozen hash with width and height nil' do
      expect(described_class::DIMENSIONS_UNKNOWN).to eq('width' => nil, 'height' => nil)
      expect(described_class::DIMENSIONS_UNKNOWN).to be_frozen
    end
  end
end
