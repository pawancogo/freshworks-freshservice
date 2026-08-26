# frozen_string_literal: true

require_relative '../../spec_helper'
require_relative '../../document_generator_helper.rb'

RSpec.describe DocumentGenerator::PublishUtils do
  include DocumentGeneratorHelper

  before_all { setup_objects }

  def setup_objects
    @service_request = create_service_request
  end

  describe '.default_email_attributes' do
    it 'returns bcc emails' do
      emails = ['he@hello.com']
      allow_any_instance_of(Workspace).to receive(:bcc_email).and_return(emails)
      expect(described_class.default_email_attributes(@service_request)[:bcc_emails]).to eq([emails])
    end
  end

  describe '#publish_document' do
    let(:document) { double('RequestedDocument') }
    let(:attachment) { double('Attachment', content: double('Content')) }
    let(:note) { double('Note', save_note!: true, id: 1) }
    let(:requested_item) { double('RequestedItem', service_request: @service_request) }
    let(:requester) { double('Requester', name: 'Test User', email: 'test@example.com', language: 'en') }
    let(:workspace) { double('Workspace', bcc_email: nil) }

    before do
      allow(document).to receive(:requested_item).and_return(requested_item)
      allow(document).to receive(:signature_meta).and_return({})
      allow(@service_request).to receive_message_chain(:notes, :build).and_return(note)
      allow(document).to receive_message_chain(:draft_attachments, :reload, :first).and_return(attachment)
      allow(note).to receive(:validate_attachment_size)
      allow(document).to receive(:update)
      allow(@service_request).to receive(:requester).and_return(requester)
      allow(@service_request).to receive(:display_id).and_return(123)
      allow(@service_request).to receive(:friendly_reply_email).and_return('noreply@example.com')
      allow(@service_request).to receive(:cc_email_hash).and_return(nil)
      allow(@service_request).to receive(:workspace).and_return(workspace)
      allow(Account.current).to receive(:system_user_from_cache).and_return(double('SystemUser', id: 1))
      allow(Account.current).to receive(:full_url).and_return('https://example.com')
      # Default stub - will be overridden in each context
      allow(Account.current).to receive(:esm_doc_list_view_m1?).and_return(false)
    end

    context 'when esm_doc_list_view_m1 is enabled' do
      before do
        allow(Account.current).to receive(:esm_doc_list_view_m1?).and_return(true)
      end

      it 'does not assign attachment to note but links document' do
        expect(note).not_to receive(:attachments=)
        expect(note).to receive(:link_document).with(document)

        described_class.publish_document(document)
      end
    end

    context 'when esm_doc_list_view_m1 is disabled' do
      before do
        allow(Account.current).to receive(:esm_doc_list_view_m1?).and_return(false)
      end

      it 'assigns attachment to note' do
        expect(note).to receive(:attachments=).with([attachment])
        expect(note).to receive(:link_document).with(document)

        described_class.publish_document(document)
      end
    end
  end
end
