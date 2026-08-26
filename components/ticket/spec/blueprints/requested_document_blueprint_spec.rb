# frozen_string_literal: true

require_relative '../spec_helper'
require Rails.root.join('components/document_generator/spec/document_generator_helper.rb')

describe RequestedDocumentBlueprint, type: :blueprint do
  include DocumentGeneratorHelper
  include TicketHelper
  include NoteHelper

  before_all do
    setup_objects
  end

  def setup_objects
    @account.make_current
    @category = create_service_category
    @catalog_item = create_service_item(@category.id)
    @service_request = create_service_request
    @catalog_requested_item = create_catalog_requested_item(@service_request.id, @catalog_item.id, 1)
    @document_template = build_doc_template(workspace_id: Workspace.current&.display_id || Workspace.primary_workspace_display_id, attachment: true)
    @note = create_note({ ticket_id: @service_request.id, source: 7, user_id: @agent.id})
    @note.update(attachments: Array(build_fixture_attachment('tables.docx', :attachments)))
    @catalog_requested_document = build_requested_document(requested_item_id: @catalog_requested_item.id, template_id: @document_template.id, user_id: @agent.id, note_id: @note.id, active: true, status: :completed, direct_attachment: true)
  end

  describe 'view: note_conversation_api' do
    it 'renders name from attachment content_file_name' do
      result = described_class.render_as_hash(@catalog_requested_document, view: :note_conversation_api)
      expect(result[:name]).to eq(@catalog_requested_document.attachment.content_file_name)
    end

    it 'renders requested_item_name' do
      result = described_class.render_as_hash(@catalog_requested_document, view: :note_conversation_api)
      expect(result[:requested_item_name]).to eq(@catalog_item.name)
    end

    it 'renders is_restricted from attachment requested_document_restricted?' do
      @catalog_requested_document.update(restricted: true)
      result = described_class.render_as_hash(@catalog_requested_document.reload, view: :note_conversation_api)
      expect(result[:is_restricted]).to be true
    end

    it 'renders last_modified_at from updated_at' do
      result = described_class.render_as_hash(@catalog_requested_document, view: :note_conversation_api)
      expect(result[:last_modified_at]).to be_present
    end

    it 'handles nil attachment for name field' do
      requested_document = build_requested_document(requested_item_id: @catalog_requested_item.id, template_id: @document_template.id, user_id: User.first.id, status: :completed, active: true)
      result = described_class.render_as_hash(requested_document, view: :note_conversation_api)
      expect(result[:name]).to be_nil
    end

    it 'handles nil attachment for is_restricted field' do
      result = described_class.render_as_hash(@catalog_requested_document.reload, view: :note_conversation_api)
      expect(result[:is_restricted]).to be false
    end
  end

  describe 'view: skeleton' do
    it 'renders ticket_id from requested_item service_request display_id' do
      result = described_class.render_as_hash(@catalog_requested_document, view: :skeleton)
      expected_display_id = @catalog_requested_document.requested_item&.service_request&.display_id
      expect(result[:ticket_id]).to eq(expected_display_id)
    end

    it 'renders ticket_id as nil when requested_item is nil' do
      doc = build_requested_document(requested_item_id: @catalog_requested_item.id, template_id: @document_template.id, user_id: @agent.id, status: :completed, active: true)
      allow(doc).to receive(:requested_item).and_return(nil)
      result = described_class.render_as_hash(doc, view: :skeleton)
      expect(result[:ticket_id]).to be_nil
    end

    it 'renders ticket_id as nil when service_request is nil' do
      doc = build_requested_document(requested_item_id: @catalog_requested_item.id, template_id: @document_template.id, user_id: @agent.id, status: :completed, active: true)
      allow(doc).to receive(:requested_item).and_return(double('RequestedItem', service_request: nil))
      result = described_class.render_as_hash(doc, view: :skeleton)
      expect(result[:ticket_id]).to be_nil
    end
  end

  describe 'view: standard' do
    let(:document) { @catalog_requested_document }

    before do
      allow(Account.current).to receive(:esm_doc_list_view?).and_return(true)
      allow(document).to receive(:status_hash).and_return({ key: 'value' })
    end

    context 'when esm_doc_list_view is true' do
      it 'includes the status field' do
        result = described_class.render_as_hash(document, view: :standard)
        expect(result[:status]).to eq({ key: 'value' })
      end
    end

    context 'when esm_doc_list_view is false' do
      before do
        allow(Account.current).to receive(:esm_doc_list_view?).and_return(false)
      end

      it 'does not include the status field' do
        result = described_class.render_as_hash(document, view: :standard)
        expect(result).not_to have_key(:status)
      end
    end
  end

end
