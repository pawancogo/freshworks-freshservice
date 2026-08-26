# frozen_string_literal: true

require 'spec_helper'
require_relative '../../document_generator_helper.rb'

RSpec.describe DocumentGenerator::StorageDataDestroyer, type: :worker do
  include DocumentGeneratorHelper

  let!(:primary_workspace) { Workspace.primary_workspace }
  let!(:storage_provider_id) { MarketplaceConfig::MKP_EXTENSION_IDS['sharepoint_document'] }
  let!(:other_storage_provider_id) { 99999 }

  let!(:template_with_storage) do
    build_doc_template(
      name: 'Template with SharePoint Storage',
      storage_app_id: storage_provider_id,
      storage_config: { 'storage_path' => 'Test/Path' },
      workspace_id: primary_workspace.id,
      attachment: true
    )
  end

  let!(:template_with_other_storage) do
    build_doc_template(
      name: 'Template with Other Storage',
      storage_app_id: other_storage_provider_id,
      storage_config: { 'storage_path' => 'Test/Path' },
      workspace_id: primary_workspace.id,
      attachment: true
    )
  end

  let!(:template_without_storage) do
    build_doc_template(
      name: 'Template without Storage',
      workspace_id: primary_workspace.id,
      attachment: true
    )
  end

  let!(:catalog_item) { build_catalog_item(workspace_id: primary_workspace.display_id, template_id: template_with_storage.id) }
  let!(:requested_item) { build_requested_item(workspace_id: primary_workspace.display_id, catalog_item_id: catalog_item.id) }

  let!(:requested_document_with_storage) do
    build_requested_document(
      name: 'Requested Document with Storage',
      template_id: template_with_storage.id,
      user_id: User.first.id,
      requested_item_id: requested_item.id,
      storage_app_id: storage_provider_id,
      storage_status: Catalog::RequestedDocument.storage_statuses[:upload_success],
      workspace_id: primary_workspace.id,
      meta: {
        'other_field' => 'preserved_value',
        'storage_meta' => {
          'actual_storage_path' => Faker::Internet.url(scheme: 'https') + '/sites/Employee/Documents/Reports/Q4.pdf',
          'error_code' => ''
        }
      }
    )
  end

  let!(:requested_document_with_storage_and_no_storage_meta) do
    build_requested_document(
      name: 'Requested Document with Storage and No Storage Meta',
      template_id: template_with_storage.id,
      user_id: User.first.id,
      requested_item_id: requested_item.id,
      storage_app_id: storage_provider_id,
      storage_status: nil,
      workspace_id: primary_workspace.id,
      meta: {
        'other_field' => 'preserved_value'
      }
    )
  end

  let!(:requested_document_with_other_storage) do
    build_requested_document(
      name: 'Requested Document with Other Storage',
      template_id: template_with_other_storage.id,
      user_id: User.first.id,
      requested_item_id: requested_item.id,
      storage_app_id: other_storage_provider_id,
      storage_status: Catalog::RequestedDocument.storage_statuses[:upload_failed],
      workspace_id: primary_workspace.id,
      meta: {
        'storage_meta' => {
          'error_code' => 'TIMEOUT_ERROR',
          'actual_storage_path' => ''
        }
      }
    )
  end

  let!(:requested_document_without_storage) do
    build_requested_document(
      name: 'Requested Document without Storage',
      template_id: template_without_storage.id,
      user_id: User.first.id,
      requested_item_id: requested_item.id,
      workspace_id: primary_workspace.id
    )
  end

  let(:args) { { "storage_provider_app_id": storage_provider_id } }

  describe '#perform' do
    context 'when cleaning up storage data' do
      before do
        described_class.new.perform(args)
      end

      it 'nullifies storage_app_id and storage_config for matching templates' do
        expect(template_with_storage.reload.storage_app_id).to be_nil
        expect(template_with_storage.reload.storage_config).to be_nil
        expect(requested_document_with_storage.reload.storage_app_id).to be_nil
        expect(requested_document_with_storage.reload.storage_status).to be_nil
        expect(requested_document_with_storage.reload.meta).not_to have_key('storage_meta')
        expect(template_with_other_storage.reload.storage_app_id).to eq(other_storage_provider_id)
        expect(template_with_other_storage.reload.storage_config).to eq({ 'storage_path' => 'Test/Path' })
        expect(requested_document_with_other_storage.reload.storage_app_id).to eq(other_storage_provider_id)
        expect(requested_document_with_other_storage.reload.storage_status).to eq('upload_failed')
        expect(requested_document_with_other_storage.reload.meta).to have_key('storage_meta')
        expect(template_without_storage.reload.storage_app_id).to be_nil
        expect(template_without_storage.reload.storage_config).to be_nil
        expect(requested_document_without_storage.reload.storage_app_id).to be_nil
        expect(requested_document_without_storage.reload.storage_status).to be_nil
      end
    end

    context 'error handling' do
      it 'logs errors if an exception occurs during template cleanup' do
        allow_any_instance_of(DocumentGenerator::StorageDataDestroyer).to receive(:update_document_templates).and_raise(StandardError.new('Template cleanup error'))
        expect { described_class.new.perform(args) }.to raise_error(StandardError)
      end

      it 'logs errors if an exception occurs during requested document cleanup' do
        allow_any_instance_of(DocumentGenerator::StorageDataDestroyer).to receive(:cleanup_requested_documents_storage_data).and_raise(StandardError.new('Document cleanup error'))
        expect { described_class.new.perform(args) }.to raise_error(StandardError)
      end
    end
  end

  after do
    template_with_storage.destroy
    template_with_other_storage.destroy
    template_without_storage.destroy
    catalog_item.destroy
    requested_item.destroy
    requested_document_with_storage.destroy
    requested_document_with_other_storage.destroy
    requested_document_without_storage.destroy
  end
end
