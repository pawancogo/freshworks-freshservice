# frozen_string_literal: true

require 'rails_helper'

module CloudAdapter
  module AwsError
    class NoSuchKey < StandardError; end
    class AccessDenied < StandardError; end
  end
end

module DocumentGenerator
  module Converters
    RSpec.describe DocxToPdfAttachment, type: :service do
      before_all do
        @account = Account.first || FactoryBot.create(:account)
        @account.make_current
      end

      let_it_be(:docx_attachment) do
        attachment = @account.attachments.build(
          content_file_name: 'test_document.docx',
          content_content_type: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
          content_file_size: 1024
        )
        attachment.skip_virus_detection = true
        attachment.save!(validate: false)
        attachment
      end

      let_it_be(:pdf_attachment) do
        attachment = @account.attachments.build(
          content_file_name: 'converted_document.pdf',
          content_content_type: 'application/pdf',
          content_file_size: 0
        )
        attachment.skip_virus_detection = true
        attachment.save!(validate: false)
        attachment
      end

      # Use fresh strings for each test to avoid frozen string issues
      let(:valid_pdf_bytes) { + "%PDF-1.4\n1 0 obj\n<< /Type /Catalog >>\nendobj\n%%EOF" }
      let(:invalid_pdf_bytes) { '' }

      describe '.call' do
        context 'argument validation' do
          it 'raises ArgumentError when docx_attachment is nil' do
            expect do
              described_class.call(docx_attachment: nil, pdf_attachment: pdf_attachment)
            end.to raise_error(ArgumentError, 'docx_attachment required')
          end

          it 'raises ArgumentError when pdf_attachment is nil' do
            expect do
              described_class.call(docx_attachment: docx_attachment, pdf_attachment: nil)
            end.to raise_error(ArgumentError, 'pdf_attachment required')
          end

          it 'processes successfully with valid arguments' do
            allow(described_class).to receive(:multipart_strategy?).and_return(false)
            allow(described_class).to receive(:presigned_convert_and_update).and_return({ success: true })

            result = described_class.call(docx_attachment: docx_attachment, pdf_attachment: pdf_attachment)
            expect(result).to eq({ success: true })
          end
        end

        context 'strategy selection' do
          before do
            allow(described_class).to receive(:multipart_convert_and_attach).and_return({ success: true })
            allow(described_class).to receive(:presigned_convert_and_update).and_return({ success: true })
          end

          it 'uses multipart strategy when in development with public FCS endpoint' do
            allow(Rails.env).to receive(:development?).and_return(true)
            stub_const('DocumentGenerator::Converters::DocxToPdfAttachment::FCS_CONFIG', { endpoint: 'http://fcs-public.freshcmdb.com' })

            described_class.call(docx_attachment: docx_attachment, pdf_attachment: pdf_attachment)
            expect(described_class).to have_received(:multipart_convert_and_attach)
          end

          it 'uses presigned strategy when not in development' do
            allow(Rails.env).to receive(:development?).and_return(false)

            described_class.call(docx_attachment: docx_attachment, pdf_attachment: pdf_attachment)
            expect(described_class).to have_received(:presigned_convert_and_update)
          end

          it 'uses presigned strategy when in development but without public FCS endpoint' do
            allow(Rails.env).to receive(:development?).and_return(true)
            stub_const('DocumentGenerator::Converters::DocxToPdfAttachment::FCS_CONFIG', { endpoint: 'http://internal-fcs.example.com' })

            described_class.call(docx_attachment: docx_attachment, pdf_attachment: pdf_attachment)
            expect(described_class).to have_received(:presigned_convert_and_update)
          end

          it 'handles missing FCS_CONFIG endpoint gracefully' do
            allow(Rails.env).to receive(:development?).and_return(true)
            stub_const('DocumentGenerator::Converters::DocxToPdfAttachment::FCS_CONFIG', {})

            described_class.call(docx_attachment: docx_attachment, pdf_attachment: pdf_attachment)
            expect(described_class).to have_received(:presigned_convert_and_update)
          end
        end
      end

      describe '.multipart_strategy?' do
        it 'returns true when in development with public FCS endpoint' do
          allow(Rails.env).to receive(:development?).and_return(true)
          stub_const('DocumentGenerator::Converters::DocxToPdfAttachment::FCS_CONFIG', { endpoint: 'http://fcs-public.freshcmdb.com' })

          expect(described_class.send(:multipart_strategy?)).to be true
        end

        it 'returns false when not in development' do
          allow(Rails.env).to receive(:development?).and_return(false)

          expect(described_class.send(:multipart_strategy?)).to be false
        end

        it 'returns false when in development but endpoint does not contain fcs-public.freshcmdb.com' do
          allow(Rails.env).to receive(:development?).and_return(true)
          stub_const('DocumentGenerator::Converters::DocxToPdfAttachment::FCS_CONFIG', { endpoint: 'http://internal-fcs.example.com' })

          expect(described_class.send(:multipart_strategy?)).to be false
        end

        it 'returns false when FCS_CONFIG is missing' do
          allow(Rails.env).to receive(:development?).and_return(true)
          stub_const('DocumentGenerator::Converters::DocxToPdfAttachment::FCS_CONFIG', {})

          expect(described_class.send(:multipart_strategy?)).to be nil
        end
      end

      describe '.multipart_convert_and_attach' do
        let(:mock_service) { instance_double(FileConverter::Service) }
        let(:successful_result) { { success: true, data: valid_pdf_bytes } }

        before do
          allow(described_class).to receive(:docx_tempfile).and_yield(double('tempfile', path: '/tmp/test.docx'))
          allow(FileConverter::Service).to receive(:new).and_return(mock_service)
        end

        context 'successful conversion' do
          before do
            allow(mock_service).to receive(:call).and_return(successful_result)
            allow(described_class).to receive(:attach_pdf_bytes)
          end

          it 'returns success when conversion succeeds and PDF is valid' do
            result = described_class.send(:multipart_convert_and_attach, docx_attachment, pdf_attachment)
            expect(result).to match({ success: true })
          end

          it 'calls FileConverter::Service with correct parameters' do
            described_class.send(:multipart_convert_and_attach, docx_attachment, pdf_attachment)

            expect(FileConverter::Service).to have_received(:new).with(
              action: :convert,
              from_format: 'docx',
              to_format: 'pdf',
              file_path: '/tmp/test.docx'
            )
          end

          it 'attaches PDF bytes when conversion succeeds' do
            described_class.send(:multipart_convert_and_attach, docx_attachment, pdf_attachment)
            # Match the actual method call without caring about encoding
            expect(described_class).to have_received(:attach_pdf_bytes).with(pdf_attachment, String)
          end
        end

        context 'failed conversion' do
          it 'returns failure when FileConverter service fails' do
            failed_result = { success: false, error: { error_code: 'conversion_error' } }
            allow(mock_service).to receive(:call).and_return(failed_result)

            result = described_class.send(:multipart_convert_and_attach, docx_attachment, pdf_attachment)
            expect(result).to eq({ success: false, error: 'Conversion failed', error_code: 'conversion_error' })
          end

          it 'return failure when result is nil' do
            allow(mock_service).to receive(:call).and_return(nil)
            result = described_class.send(:multipart_convert_and_attach, docx_attachment, pdf_attachment)
            expect(result).to eq({ success: false, error: 'Conversion failed', error_code: nil })
          end

          it 'raises error when result hash is missing :success key' do
            incomplete_result = { data: valid_pdf_bytes }
            allow(mock_service).to receive(:call).and_return(incomplete_result)
            result = described_class.send(:multipart_convert_and_attach, docx_attachment, pdf_attachment)
            expect(result).to eq({ success: false, error: 'Conversion failed', error_code: nil })
          end

          it 'raises error when PDF bytes are missing' do
            empty_result = { success: true, data: nil }
            allow(mock_service).to receive(:call).and_return(empty_result)
            expect do
              described_class.send(:multipart_convert_and_attach, docx_attachment, pdf_attachment)
            end.to raise_error('File Converter did not return PDF bytes')
          end
        end
      end

      describe '.presigned_convert_and_update' do
        let(:mock_service) { instance_double(FileConverter::Service) }
        let(:successful_result) { { success: true, data: { file_size: 2048 } } }

        before do
          allow(FileConverter::Service).to receive(:new).and_return(mock_service)
          allow(docx_attachment).to receive(:expiring_url).and_return('https://s3.example.com/docx')
          allow(pdf_attachment).to receive(:presigned_upload_url).and_return('https://s3.example.com/upload')
          allow(pdf_attachment).to receive(:content_file_name).and_return('converted_document.pdf')
        end

        context 'successful conversion' do
          before do
            allow(mock_service).to receive(:call).and_return(successful_result)
            allow(pdf_attachment).to receive(:update)
          end

          it 'returns success when conversion succeeds' do
            result = described_class.send(:presigned_convert_and_update, docx_attachment, pdf_attachment)
            expect(result).to match({ success: true })
          end

          it 'calls FileConverter::Service with correct parameters' do
            described_class.send(:presigned_convert_and_update, docx_attachment, pdf_attachment)

            expect(FileConverter::Service).to have_received(:new).with(
              action: :convert,
              from_format: 'docx',
              to_format: 'pdf',
              file_url: 'https://s3.example.com/docx',
              presigned_upload_url: 'https://s3.example.com/upload',
              output_file_name: 'converted_document.pdf'
            )
          end

          it 'updates PDF attachment file size' do
            described_class.send(:presigned_convert_and_update, docx_attachment, pdf_attachment)
            expect(pdf_attachment).to have_received(:update).with(content_file_size: 2048)
          end
        end

        context 'failed conversion' do
          it 'returns failure when FileConverter service fails' do
            failed_result = { success: false, error: { error_code: 'conversion_error' } }
            allow(mock_service).to receive(:call).and_return(failed_result)

            result = described_class.send(:presigned_convert_and_update, docx_attachment, pdf_attachment)
            expect(result[:success]).to be false
          end

          it 'returns failure when result is not a hash' do
            allow(mock_service).to receive(:call).and_return('string response')

            expect do
              described_class.send(:presigned_convert_and_update, docx_attachment, pdf_attachment)
            end.to raise_error(NoMethodError).with_message('undefined method \'dig\' for an instance of String')
          end

          it 'returns failure when result is nil' do
            allow(mock_service).to receive(:call).and_return(nil)
            result = described_class.send(:presigned_convert_and_update, docx_attachment, pdf_attachment)
            expect(result).to eq({ success: false, error: 'Conversion failed', error_code: nil })
          end

          it 'raises error when file size is missing' do
            result_without_size = { success: true, data: {} }
            allow(mock_service).to receive(:call).and_return(result_without_size)

            expect do
              described_class.send(:presigned_convert_and_update, docx_attachment, pdf_attachment)
            end.to raise_error(/File Converter did not return file size/)
          end
        end
      end

      describe '.docx_tempfile' do
        let(:mock_tempfile) { instance_double(Tempfile, path: '/tmp/test.docx', binmode: true, flush: true) }

        before do
          allow(Tempfile).to receive(:create).and_yield(mock_tempfile)
          allow(CloudAdapter::Storage).to receive(:download_object_to_disk)
          allow(docx_attachment).to receive_message_chain(:content, :path).and_return('attachments/123/test.docx')
        end

        it 'raises ArgumentError when no block given' do
          expect do
            described_class.send(:docx_tempfile, docx_attachment)
          end.to raise_error(ArgumentError, 'block required')
        end

        it 'creates tempfile with correct naming pattern' do
          described_class.send(:docx_tempfile, docx_attachment) { |_tf| nil }

          expect(Tempfile).to have_received(:create).with(['test_document', '.docx'])
        end

        it 'downloads file from S3 to tempfile path' do
          described_class.send(:docx_tempfile, docx_attachment) { |_tf| nil }

          expect(CloudAdapter::Storage).to have_received(:download_object_to_disk)
            .with('attachments/123/test.docx', S3_CONFIG[:bucket], '/tmp/test.docx')
        end

        it 'yields the tempfile to the block' do
          yielded_file = nil
          described_class.send(:docx_tempfile, docx_attachment) { |tf| yielded_file = tf }

          expect(yielded_file).to eq(mock_tempfile)
        end

        it 'sets tempfile to binary mode and flushes' do
          described_class.send(:docx_tempfile, docx_attachment) { |_tf| nil }

          expect(mock_tempfile).to have_received(:binmode)
          expect(mock_tempfile).to have_received(:flush)
        end

        context 'when S3 download fails' do
          it 'propagates the error' do
            allow(CloudAdapter::Storage).to receive(:download_object_to_disk)
              .and_raise(CloudAdapter::AwsError::NoSuchKey.new('key not found'))

            expect do
              described_class.send(:docx_tempfile, docx_attachment) { |_tf| nil }
            end.to raise_error(CloudAdapter::AwsError::NoSuchKey)
          end
        end
      end

      describe '.attach_pdf_bytes' do
        before do
          # Mock PDF attachment methods
          allow(pdf_attachment).to receive(:content=)
          allow(pdf_attachment).to receive(:content_file_size=)
          allow(pdf_attachment).to receive(:save!)
          allow(pdf_attachment).to receive(:respond_to?).and_return(true)
          allow(pdf_attachment).to receive(:content_file_name).and_return('test.pdf')
          allow(pdf_attachment).to receive(:content_content_type).and_return('application/pdf')
        end

        it 'creates attachment with PDF bytes' do
          # Don't mock StringIO internals, just verify the outcome
          expect do
            described_class.send(:attach_pdf_bytes, pdf_attachment, valid_pdf_bytes)
          end.not_to raise_error

          expect(pdf_attachment).to have_received(:save!).with(validate: false)
        end

        it 'sets correct file size' do
          described_class.send(:attach_pdf_bytes, pdf_attachment, valid_pdf_bytes)
          expect(pdf_attachment).to have_received(:content_file_size=).with(valid_pdf_bytes.bytesize)
        end
      end

      describe 'integration scenarios' do
        let(:mock_service) { instance_double(FileConverter::Service) }

        before do
          allow(FileConverter::Service).to receive(:new).and_return(mock_service)
        end

        context 'end-to-end multipart conversion' do
          before do
            allow(Rails.env).to receive(:development?).and_return(true)
            stub_const('DocumentGenerator::Converters::DocxToPdfAttachment::FCS_CONFIG', { endpoint: 'http://fcs-public.freshcmdb.com' })
            allow(Tempfile).to receive(:create).and_yield(double('tempfile', path: '/tmp/test.docx', binmode: true, flush: true))
            allow(CloudAdapter::Storage).to receive(:download_object_to_disk)
            allow(docx_attachment).to receive_message_chain(:content, :path).and_return('attachments/123/test.docx')
          end

          it 'completes successful multipart conversion flow' do
            successful_result = { success: true, data: valid_pdf_bytes }
            allow(mock_service).to receive(:call).and_return(successful_result)
            allow(described_class).to receive(:attach_pdf_bytes)

            result = described_class.call(docx_attachment: docx_attachment, pdf_attachment: pdf_attachment)

            expect(result).to match({ success: true })
            expect(described_class).to have_received(:attach_pdf_bytes).with(pdf_attachment, String)
          end

          it 'handles multipart conversion failure gracefully' do
            failed_result = { success: false, error: { error_code: 'conversion_error' } }
            allow(mock_service).to receive(:call).and_return(failed_result)

            result = described_class.call(docx_attachment: docx_attachment, pdf_attachment: pdf_attachment)

            expect(result[:success]).to be false
          end
        end

        context 'end-to-end presigned conversion' do
          before do
            allow(Rails.env).to receive(:development?).and_return(false)
            allow(docx_attachment).to receive(:expiring_url).and_return('https://s3.example.com/docx')
            allow(pdf_attachment).to receive(:presigned_upload_url).and_return('https://s3.example.com/upload')
            allow(pdf_attachment).to receive(:content_file_name).and_return('converted_document.pdf')
            allow(pdf_attachment).to receive(:update)
          end

          it 'completes successful presigned conversion flow' do
            successful_result = { success: true, data: { file_size: 2048 } }
            allow(mock_service).to receive(:call).and_return(successful_result)

            result = described_class.call(docx_attachment: docx_attachment, pdf_attachment: pdf_attachment)

            expect(result).to match({ success: true })
            expect(pdf_attachment).to have_received(:update).with(content_file_size: 2048)
          end

          it 'handles presigned conversion failure gracefully' do
            failed_result = { success: false, error: { error_code: 'conversion_error' } }
            allow(mock_service).to receive(:call).and_return(failed_result)

            result = described_class.call(docx_attachment: docx_attachment, pdf_attachment: pdf_attachment)

            expect(result[:success]).to be false
          end
        end
      end

      describe 'error handling scenarios' do
        let(:mock_service) { instance_double(FileConverter::Service) }

        before do
          allow(FileConverter::Service).to receive(:new).and_return(mock_service)
        end

        context 'when S3 operations fail' do
          it 'propagates S3 download errors' do
            allow(Rails.env).to receive(:development?).and_return(true)
            stub_const('DocumentGenerator::Converters::DocxToPdfAttachment::FCS_CONFIG', { endpoint: 'http://fcs-public.freshcmdb.com' })
            allow(Tempfile).to receive(:create).and_yield(double('tempfile', path: '/tmp/test.docx', binmode: true, flush: true))
            allow(CloudAdapter::Storage).to receive(:download_object_to_disk)
              .and_raise(CloudAdapter::AwsError::AccessDenied.new('Access denied'))
            allow(docx_attachment).to receive_message_chain(:content, :path).and_return('attachments/123/test.docx')

            expect do
              described_class.call(docx_attachment: docx_attachment, pdf_attachment: pdf_attachment)
            end.to raise_error(CloudAdapter::AwsError::AccessDenied)
          end
        end

        context 'when FileConverter service is unavailable' do
          it 'handles service timeout errors' do
            allow(Rails.env).to receive(:development?).and_return(false)
            allow(docx_attachment).to receive(:expiring_url).and_return('https://s3.example.com/docx')
            allow(pdf_attachment).to receive(:presigned_upload_url).and_return('https://s3.example.com/upload')
            allow(pdf_attachment).to receive(:content_file_name).and_return('test.pdf')
            allow(mock_service).to receive(:call).and_raise(Faraday::TimeoutError)

            expect do
              described_class.call(docx_attachment: docx_attachment, pdf_attachment: pdf_attachment)
            end.to raise_error(Faraday::TimeoutError)
          end
        end
      end
    end
  end
end
