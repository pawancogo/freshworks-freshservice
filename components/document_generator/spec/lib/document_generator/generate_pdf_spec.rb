# frozen_string_literal: true

require 'rails_helper'
require Rails.root.join('components/document_generator/spec/document_generator_helper.rb')

module DocumentGenerator
  RSpec.describe GeneratePdf, type: :service do
    include AccountHelper
    include UsersHelper
    include DocumentGeneratorHelper

    let(:account) { @account }
    let(:requested_document_double) { instance_double('Catalog::RequestedDocument', generated_file_name: 'test.pdf') }
    let(:attachment_double) { instance_double('Helpdesk::Attachment', attachable: requested_document_double, id: 1, content_file_name: 'doc.docx') }
    let(:preview_code) { 'preview123' }
    let(:args) do
      {
        attachment_id: 1,
        generator_type: 'pdf',
        requester_name: 'Tester',
        preview_code: preview_code,
      }
    end

    subject(:service) { described_class.new(args) }

    before do
      account.make_current
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive_message_chain(:attachments, :find_by).and_return(attachment_double)
      allow_any_instance_of(described_class).to receive(:ATTACHMENT_WHITELIST).and_return({ 'pdf' => 'application/pdf' })
      allow_any_instance_of(described_class).to receive(:generator_type).and_return('pdf')
      allow_any_instance_of(described_class).to receive(:file_content).and_return(Base64.encode64('PDFDATA'))
      allow_any_instance_of(described_class).to receive(:preview_code).and_return('preview123')
    end

    describe '#generate_pdf' do
      let(:pdf_attachment) { instance_double(Helpdesk::Attachment, id: 123, attachable_id: 456, content_file_name: 'test.pdf', destroy: true) }
      let(:json_response) { { id: 123, active_requested_document_id: 456 } }

      before do
        allow(service).to receive(:create_dummy_attachment).and_return(pdf_attachment)
        allow(DocumentGenerator::Converters::DocxToPdfAttachment).to receive(:call).and_return({ success: true })
        allow(service).to receive(:cleanup_old_draft_attachments)
        allow(Helpdesk::AttachmentBlueprint).to receive(:render_as_json).and_return(json_response)
        allow(service).to receive(:set_preview_code)
      end

      it 'generates PDF and sets draft_attachment and json_response' do
        service.generate_pdf
        expect(service.instance_variable_get(:@draft_attachment)).to eq(pdf_attachment)
        expect(service.instance_variable_get(:@json_response)).to eq(json_response)
      end

      it 'calls cleanup_old_draft_attachments with pdf_attachment' do
        expect(service).to receive(:cleanup_old_draft_attachments).with(pdf_attachment)
        service.generate_pdf
      end

      it 'sets active_requested_document_id in json_response' do
        service.generate_pdf
        expect(service.instance_variable_get(:@json_response)[:active_requested_document_id]).to eq(pdf_attachment.attachable_id)
      end

      it 'calls set_preview_code' do
        expect(service).to receive(:set_preview_code)
        service.generate_pdf
      end

      context 'when conversion fails' do
        before do
          allow(DocumentGenerator::Converters::DocxToPdfAttachment).to receive(:call).and_return({ success: false })
        end

        it 'sets error redis key when conversion fails' do
          expect { service.generate_pdf }.to raise_error
          expect(BaseRedis.get_key(preview_code)).to eq({ "status" => "failed" }.to_json)
        end
      end

      context 'when an exception occurs' do
        before do
          allow(DocumentGenerator::Converters::DocxToPdfAttachment).to receive(:call).and_raise(StandardError.new('conversion error'))
        end

        it 'sets error redis key when exception occurs' do
          expect { service.generate_pdf }.to raise_error(StandardError, 'conversion error')
          expect(BaseRedis.get_key(preview_code)).to eq({ "status" => "failed" }.to_json)
        end
      end

      context 'when Result::Error with code is raised inside generator_rescue block' do
        before do
          allow(DocumentGenerator::Converters::DocxToPdfAttachment).to receive(:call)
            .and_raise(Result::Error.new(code: :fcs_conversion_failure))
        end

        it 'sets redis payload with status and error_code and calls ErrorHandler' do
          allow(Result::ErrorHandler).to receive(:call).and_call_original

          expect { service.generate_pdf }.to raise_error(Result::Error) do |e|
            expect(e.code).to eq(:fcs_conversion_failure)
          end
          expect(BaseRedis.get_key(preview_code)).to eq({ "status" => "failed", "error_code" => "fcs_conversion_failure" }.to_json)
          expect(Result::ErrorHandler).to have_received(:call)
        end
      end

      context 'when Result::Error with code :previous_signature_cancellation_failed is raised inside generator_rescue block' do
        before do
          allow(DocumentGenerator::Converters::DocxToPdfAttachment).to receive(:call)
            .and_raise(Result::Error.new(code: :previous_signature_cancellation_failed))
        end

        it 'sets redis payload and re-raises without calling ErrorHandler' do
          expect(Result::ErrorHandler).not_to receive(:call)

          expect { service.generate_pdf }.to raise_error(Result::Error) do |e|
            expect(e.code).to eq(:previous_signature_cancellation_failed)
          end
          expect(BaseRedis.get_key(preview_code)).to eq(
            { "status" => "failed", "error_code" => "previous_signature_cancellation_failed" }.to_json
          )
        end
      end

      context 'when exception is raised and preview_code is blank (Base#generator_rescue skips redis)' do
        before do
          allow_any_instance_of(described_class).to receive(:preview_code).and_return(nil)
          allow(DocumentGenerator::Converters::DocxToPdfAttachment).to receive(:call)
            .and_raise(StandardError.new('conversion error'))
        end

        it 'does not call BaseRedis.set_key_and_expiry and calls ErrorHandler' do
          allow(Result::ErrorHandler).to receive(:call).and_call_original
          expect(BaseRedis).not_to receive(:set_key_and_expiry)

          expect { service.generate_pdf }.to raise_error(StandardError, 'conversion error')
          expect(Result::ErrorHandler).to have_received(:call)
        end
      end
    end

    describe '#create_temp_file' do
      it 'creates a temp file with decoded content' do
        file = service.create_temp_file
        expect(File.exist?(file.path)).to be true
        expect(File.read(file.path)).to eq('PDFDATA')
        File.delete(file.path)
      end
    end

    describe '#att_s3_path (private)' do
      it 'returns s3 path for the attachment' do
        allow(Helpdesk::Attachment).to receive(:s3_path).with(attachment_double.id, attachment_double.content_file_name).and_return('s3/path')
        expect(service.send(:att_s3_path)).to eq('s3/path')
      end
    end

    describe '#cleanup_old_draft_attachments' do
      let(:parent_entity) { instance_double('Catalog::RequestedItem') }
      let(:requested_document_entity) { instance_double('Catalog::RequestedDocument') }
      let(:draft_attachment1) { instance_double('Helpdesk::Attachment', id: 1) }
      let(:draft_attachment2) { instance_double('Helpdesk::Attachment', id: 2) }

      before do
        service.instance_variable_set(:@parent_entity, parent_entity)
        allow(parent_entity).to receive_message_chain(:requested_documents, :active, :unpublished, :last).and_return(requested_document_entity)
        allow(requested_document_entity).to receive(:draft_attachments).and_return([draft_attachment1, draft_attachment2])
        allow(draft_attachment1).to receive(:id).and_return(1)
        allow(draft_attachment1).to receive(:attachable_type).and_return('Helpdesk::Note')
        allow(draft_attachment2).to receive(:id).and_return(2)
        allow(draft_attachment1).to receive(:destroy)
        allow(draft_attachment2).to receive(:destroy)
      end

      it 'destroys all draft attachments except skip_attachment' do
        service.send(:cleanup_old_draft_attachments, draft_attachment1)
        expect(draft_attachment2).to have_received(:destroy)
        expect(draft_attachment1).not_to have_received(:destroy)
      end

      it 'destroys all draft attachments except skip_attachment' do
        allow(Account).to receive(:esm_doc_list_view_m1?).and_return(true)
        allow(draft_attachment1).to receive(:attachable_type).and_return('Catalog::RequestedDocument')
        service.send(:cleanup_old_draft_attachments, draft_attachment1)
        expect(draft_attachment2).to have_received(:destroy)
        expect(draft_attachment1).not_to have_received(:destroy)
      end

      it 'does nothing if unpublished_requested_document is nil' do
        allow(parent_entity).to receive_message_chain(:requested_documents, :active, :unpublished, :last).and_return(nil)
        expect do
          service.send(:cleanup_old_draft_attachments, draft_attachment1)
        end.not_to raise_error
      end

      it 'does nothing if draft_attachments is empty' do
        allow(requested_document_entity).to receive(:draft_attachments).and_return([])
        expect do
          service.send(:cleanup_old_draft_attachments, draft_attachment1)
        end.not_to raise_error
      end
    end
  end
end
