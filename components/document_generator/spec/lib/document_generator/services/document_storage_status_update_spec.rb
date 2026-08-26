# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../document_generator_helper'

RSpec.describe DocumentGenerator::Services::DocumentStorageStatusUpdate, type: :unit do
  include DocumentGeneratorHelper

  before do
    stub_request(:any, /fs-attachment-test\.s3\.amazonaws\.com/).to_return(status: 200, body: '', headers: {})
    prepare_document_storage_status_spec_account!
    stub_request(:any, /fs-attachment-test\.s3\.amazonaws\.com/).to_return(status: 200, body: '', headers: {})
    @document_template = build_doc_template(attachment: true, workspace_id: @primary_ws.display_id)
    @document_template.build_form(name: 'Test Form', account_id: @account.id).save!
    @catalog_item = build_catalog_item(workspace_id: @primary_ws.display_id, template_id: @document_template.id)
    @requested_item = build_requested_item(workspace_id: @primary_ws.display_id, catalog_item_id: @catalog_item.id)
  end

  # Do not name this `setup`: RSpec::Core::ExampleGroup defines `setup` for internal use; calling `super`
  # from a custom `setup` runs that API and raises when invoked from `before`.
  def prepare_document_storage_status_spec_account!
    @account.reload
    @agent.make_current
    @primary_ws = Workspace.primary_workspace
    @primary_ws.make_current
  end

  def build_doc_with_storage(provider_name)
    app_id = DocumentStorageProviderRegistry.app_id_for(provider_name)
    doc = build_requested_document(
      template_id: @document_template.id,
      user_id: @agent.id,
      requested_item_id: @requested_item.id,
      active: true,
      status: :signature_awaiting
    )
    doc.storage_app_id = app_id if app_id.present?
    doc.save!
    doc
  end

  # Service is provider-agnostic: same validation and update for any storage app (SharePoint, Box, etc.).
  describe 'provider-agnostic behaviour' do
    DocumentStorageProviderRegistry.all.each do |provider_name|
      registry_app_id = DocumentStorageProviderRegistry.app_id_for(provider_name)

      context "when document has storage_app_id for #{provider_name}" do
        before do
          expect(registry_app_id).to(
            be_present,
            "Provider #{provider_name.inspect} must have an extension id in config/marketplace.yml " \
            '(mkp_extension_ids → MarketplaceConfig::MKP_EXTENSION_IDS). Do not prune these examples at load time; ' \
            'misconfiguration must fail here instead of passing with no coverage.'
          )
        end

        let(:document) { build_doc_with_storage(provider_name) }

        it 'updates to upload_success with actual_storage_path' do
          result = described_class.call(
            document: document,
            storage_status: 'upload_success',
            storage_meta: { actual_storage_path: "/#{provider_name}/path/doc.pdf" }
          )
          expect(result).to be_success
          document.reload
          expect(document.storage_status).to eq('upload_success')
          expect(document.meta['storage_meta']['actual_storage_path']).to eq("/#{provider_name}/path/doc.pdf")
        end

        it 'updates to upload_failed with error_code' do
          result = described_class.call(
            document: document,
            storage_status: 'upload_failed',
            storage_meta: { error_code: 'TIMEOUT' }
          )
          expect(result).to be_success
          document.reload
          expect(document.storage_status).to eq('upload_failed')
          expect(document.meta['storage_meta']['error_code']).to eq('TIMEOUT')
        end

        it 'returns failure when upload_success without actual_storage_path' do
          result = described_class.call(
            document: document,
            storage_status: 'upload_success',
            storage_meta: {}
          )
          expect(result).to be_failure
          expect(document.errors.full_messages.join).to include('actual_storage_path')
        end

        it 'returns failure when upload_failed without error_code' do
          result = described_class.call(
            document: document,
            storage_status: 'upload_failed',
            storage_meta: {}
          )
          expect(result).to be_failure
          expect(document.errors.full_messages.join).to include('error_code')
        end
      end
    end
  end
end
