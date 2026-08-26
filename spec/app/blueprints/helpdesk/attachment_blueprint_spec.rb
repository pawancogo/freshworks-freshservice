# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('components/document_generator/spec/document_generator_helper.rb')

describe Helpdesk::AttachmentBlueprint, type: :blueprint do
  include ::DocumentGeneratorHelper
  include ::TicketHelper
  include ::NoteHelper

  before_all do
    setup_objects
  end

  def setup_objects
    @account.make_current
    @category = create_service_category
    @catalog_item = create_service_item(@category.id)
    @service_request = create_service_request
    @catalog_requested_item = create_catalog_requested_item(@service_request.id, @catalog_item.id, 1)
    @document_template = build_doc_template(workspace_id: Workspace.current&.display_id || Workspace.primary_workspace_display_id, state: :active, attachment: true)
    @note = create_note({ ticket_id: @service_request.id, source: 7, user_id: @agent.id })
    @catalog_requested_document = build_requested_document(requested_item_id: @catalog_requested_item.id, template_id: @document_template.id, user_id: @agent.id, note_id: @note.id, active: true, status: :completed, direct_attachment: true)
  end

  describe 'view: requested_document_meta' do
    context 'when flag is enabled' do
      before { allow(Account.current).to receive(:esm_doc_list_view_m1?).and_return(true) }

      it 'renders active field for Catalog::RequestedDocument attachments' do
        result = described_class.render_as_hash(@catalog_requested_document.attachment, view: :requested_document_meta)
        expect(result[:active]).to be true
      end

      it 'renders last_modified_at for Catalog::RequestedDocument attachments' do
        result = described_class.render_as_hash(@catalog_requested_document.attachment, view: :requested_document_meta)
        expect(result[:last_modified_at]).to be_present
      end

      it 'renders requested_item_name for Catalog::RequestedDocument attachments' do
        result = described_class.render_as_hash(@catalog_requested_document.attachment, view: :requested_document_meta)
        expect(result[:requested_item_name]).to eq(@catalog_item.name)
      end

      it 'renders storage_meta for Catalog::RequestedDocument attachments when storage is configured' do
        @catalog_requested_document.update(storage_app_id: MarketplaceConfig::MKP_EXTENSION_IDS['sharepoint_document'], storage_status: :upload_success)
        result = described_class.render_as_hash(@catalog_requested_document.attachment, view: :requested_document_meta)
        expect(result[:storage_meta]).to be_present
      end

      it 'renders active field for Helpdesk::Note attachments when flag is enabled' do
        result = described_class.render_as_hash(@catalog_requested_document.attachment, view: :requested_document_meta)
        expect(result[:active]).to be true
      end

      it 'renders last_modified_at for Helpdesk::Note attachments when flag is enabled' do
        result = described_class.render_as_hash(@catalog_requested_document.attachment, view: :requested_document_meta)
        expect(result[:last_modified_at]).to be_present
      end

      it 'renders requested_item_name for Helpdesk::Note attachments when flag is enabled' do
        result = described_class.render_as_hash(@catalog_requested_document.attachment, view: :requested_document_meta)
        expect(result[:requested_item_name]).to eq(@catalog_item.name)
      end

      it 'renders storage_meta for Helpdesk::Note attachments when flag is enabled and storage is configured' do
        @catalog_requested_document.update(storage_app_id: MarketplaceConfig::MKP_EXTENSION_IDS['sharepoint_document'], storage_status: :upload_success)
        result = described_class.render_as_hash(@catalog_requested_document.attachment, view: :requested_document_meta)
        expect(result[:storage_meta]).to be_present
      end
    end

    # TODO: Remove this entire context block during esm_doc_list_view_m1 cleanup
    context 'when flag is disabled' do
      before_all do
        @disabled_note = create_note({ ticket_id: @service_request.id, source: 7, user_id: @agent.id })
        @disabled_catalog_requested_document = build_requested_document(
          requested_item_id: @catalog_requested_item.id,
          template_id: @document_template.id,
          user_id: @agent.id,
          note_id: @disabled_note.id,
          active: true,
          status: :completed,
          direct_attachment: true
        )
        attachment = build_fixture_attachment('tables.docx', :attachments)
        @disabled_note.update(attachments: [attachment])
      end
      before { allow(Account.current).to receive(:esm_doc_list_view_m1?).and_return(false) }

      it 'renders active field for Note attachments' do
        result = described_class.render_as_hash(@disabled_catalog_requested_document.attachment, view: :requested_document_meta)
        expect(result[:active]).to be true
      end

      it 'renders last_modified_at for Note attachments' do
        result = described_class.render_as_hash(@disabled_catalog_requested_document.attachment, view: :requested_document_meta)
        expect(result[:last_modified_at]).to be_present
      end

      it 'renders requested_item_name for Note attachments' do
        result = described_class.render_as_hash(@disabled_catalog_requested_document.attachment, view: :requested_document_meta)
        expect(result[:requested_item_name]).to eq(@catalog_item.name)
      end

      it 'renders storage_meta for Note attachments when storage is configured' do
        @disabled_catalog_requested_document.reload.update(storage_app_id: MarketplaceConfig::MKP_EXTENSION_IDS['sharepoint_document'], storage_status: :upload_success)
        result = described_class.render_as_hash(@disabled_catalog_requested_document.reload.attachment, view: :requested_document_meta)
        expect(result[:storage_meta]).to be_present
      end
    end
  end
end
