# frozen_string_literal: true

require 'spec_helper'
require_relative '../spec_helper'
require_relative '../document_generator_helper'

RSpec.describe DocumentTemplate, type: :model  do
  include ::DocumentGeneratorHelper
  describe '#import' do
    let(:doc_temp_config) { InstanceManagement::Modules::DocumentTemplateConfiguration.new }
    let(:template) { DocumentTemplate.new }
    let(:api_name) { 'api_name' }
    let(:model_hash) { { name: 'Test Template', attachment: { content_path: 'url', content_content_type: 'application/pdf', content_file_size: 123, content_file_name: 'file.pdf' } } }

    it 'calls import_result if template.save! succeeds' do
      allow(doc_temp_config).to receive(:scoper).and_return(double(new: template))
      allow(template).to receive(:assign_attributes)
      allow(template).to receive(:save!).and_return(true)
      allow(doc_temp_config).to receive(:import_result)

      doc_temp_config.import(template, api_name, model_hash)
      expect(doc_temp_config).to have_received(:import_result).with(:completed, template)
    end

    it 'does not call import_result if template.save! fails' do
      allow(doc_temp_config).to receive(:scoper).and_return(double(new: template))
      allow(template).to receive(:assign_attributes)
      allow(template).to receive(:save!).and_raise(ActiveRecord::RecordInvalid.new(template))
      allow(doc_temp_config).to receive(:import_result)

      expect do
        doc_temp_config.import(template, api_name, model_hash)
      end.to raise_error(ActiveRecord::RecordInvalid)
      expect(doc_temp_config).not_to have_received(:import_result)
    end
  end

  describe 'storage path validation' do
    let(:workspace) { Workspace.current || create_workspace }
    let(:account) { Account.current }

    context 'when storage path validation fails with blank path error' do
      it 'adds storage_path_blank error when validator returns blank error' do
        template = DocumentTemplate.new(
          name: 'Test Template',
          workspace_id: workspace.display_id,
          storage_app_id: MarketplaceConfig::MKP_EXTENSION_IDS['sharepoint_document'],
          storage_config: { 'storage_path' => 'some_path' }
        )

        error_result = double('Result', success?: false, errors: [
          double('Error', code: :storage_path_blank, details: 'Storage path cannot be blank')
        ])
        allow_any_instance_of(DocumentGenerator::StoragePathValidator).to receive(:validate_storage_path).and_return(error_result)

        expect(template.valid?).to be false
        expect(template.errors[:storage_path]).to include(I18n.t('js_translations.document_template.storage_path_required'))
      end

      it 'adds storage_path error when storage_config is empty' do
        template = DocumentTemplate.new(
          name: 'Test Template',
          workspace_id: workspace.display_id,
          storage_app_id: MarketplaceConfig::MKP_EXTENSION_IDS['sharepoint_document'],
          storage_config: { 'storage_path' => '' }
        )

        expect(template.valid?).to be false
        expect(template.errors[:storage_path]).to include(I18n.t('js_translations.document_template.storage_path_required'))
      end
    end

    context 'when storage path validation fails with restricted characters' do
      it 'adds storage_path_restricted_characters error to template' do
        template = DocumentTemplate.new(
          name: 'Test Template',
          workspace_id: workspace.display_id,
          storage_app_id: MarketplaceConfig::MKP_EXTENSION_IDS['sharepoint_document'],
          storage_config: { 'storage_path' => 'path/with:invalid*chars' }
        )

        error_result = double('Result', success?: false, errors: [
          double('Error', code: :storage_path_restricted_characters, details: ':, *')
        ])
        allow_any_instance_of(DocumentGenerator::StoragePathValidator).to receive(:validate_storage_path).and_return(error_result)

        expect(template.valid?).to be false
        expect(template.errors[:storage_path]).to include(I18n.t('js_translations.document_template.invalid_storage_path_error', characters: ':, *'))
      end
    end

    context 'when storage path validation fails with unsupported placeholders' do
      it 'adds unsupported_placeholders error to template' do
        template = DocumentTemplate.new(
          name: 'Test Template',
          workspace_id: workspace.display_id,
          storage_app_id: MarketplaceConfig::MKP_EXTENSION_IDS['sharepoint_document'],
          storage_config: { 'storage_path' => 'path/{{invalid_placeholder}}' }
        )

        error_result = double('Result', success?: false, errors: [
          double('Error', code: :unsupported_placeholders, details: '{{invalid_placeholder}}')
        ])
        allow_any_instance_of(DocumentGenerator::StoragePathValidator).to receive(:validate_storage_path).and_return(error_result)

        expect(template.valid?).to be false
        expect(template.errors[:storage_path]).to include(I18n.t('js_translations.document_template.unsupported_placeholders'))
      end
    end

    context 'when storage path validation fails with unknown error code' do
      it 'adds generic error details to template' do
        template = DocumentTemplate.new(
          name: 'Test Template',
          workspace_id: workspace.display_id,
          storage_app_id: MarketplaceConfig::MKP_EXTENSION_IDS['sharepoint_document'],
          storage_config: { 'storage_path' => 'path/with/error' }
        )

        error_result = double('Result', success?: false, errors: [
          double('Error', code: :unknown_error, details: 'Some unknown error occurred')
        ])
        allow_any_instance_of(DocumentGenerator::StoragePathValidator).to receive(:validate_storage_path).and_return(error_result)

        expect(template.valid?).to be false
        expect(template.errors[:storage_path]).to include('Some unknown error occurred')
      end
    end

    context 'when storage path validation succeeds' do
      it 'does not add errors to template' do
        template = DocumentTemplate.new(
          name: 'Test Template',
          workspace_id: workspace.display_id,
          storage_app_id: MarketplaceConfig::MKP_EXTENSION_IDS['sharepoint_document'],
          storage_config: { 'storage_path' => 'valid/path' }
        )

        success_result = double('Result', success?: true)
        allow_any_instance_of(DocumentGenerator::StoragePathValidator).to receive(:validate_storage_path).and_return(success_result)

        template.valid?
        expect(template.errors[:storage_path]).to be_empty
      end
    end

    context 'when storage_fields_changed? is checked' do
      before_all do
        @account = Account.current
      end

      it 'returns true for new record' do
        template = DocumentTemplate.new(
          name: 'Test Template',
          workspace_id: workspace.display_id
        )
        expect(template.send(:storage_fields_changed?)).to be true
      end

      it 'returns true when storage_app_id changes' do
        template = build_doc_template(
          name: 'Test Template',
          workspace_id: workspace.display_id,
          attachment: true
        )
        template.storage_app_id = MarketplaceConfig::MKP_EXTENSION_IDS['sharepoint_document']
        expect(template.send(:storage_fields_changed?)).to be true
      end

      it 'returns true when storage_config changes' do
        template = build_doc_template(
          name: 'Test Template',
          workspace_id: workspace.display_id,
          attachment: true,
          storage_app_id: MarketplaceConfig::MKP_EXTENSION_IDS['sharepoint_document'],
          storage_config: { 'storage_path' => 'initial/path' }
        )

        template.storage_config = { 'storage_path' => 'changed/path' }
        expect(template.send(:storage_fields_changed?)).to be true
      end

      it 'returns false when neither storage_app_id nor storage_config changes' do
        template = build_doc_template(
          name: 'Test Template',
          workspace_id: workspace.display_id,
          attachment: true,
          storage_app_id: MarketplaceConfig::MKP_EXTENSION_IDS['OneDrive'],
          storage_config: { 'storage_path' => 'initial/path' }
        )

        template.reload
        template.name = 'New Name'
        expect(template.send(:storage_fields_changed?)).to be false
      end
    end
  end

  describe '#delete_documents_on_ticket_delete' do
    let(:workspace) { Workspace.current || create_workspace }

    it 'returns nil when configs is nil' do
      template = DocumentTemplate.new(
        name: 'Test Template',
        workspace_id: workspace.display_id,
        configs: nil
      )
      expect(template.delete_documents_on_ticket_delete).to be_nil
    end

    it 'returns nil when delete_documents_on_ticket_delete key is not present in configs' do
      template = DocumentTemplate.new(
        name: 'Test Template',
        workspace_id: workspace.display_id,
        configs: { 'placeholders' => [] }
      )
      expect(template.delete_documents_on_ticket_delete).to be_nil
    end

    it 'returns true when delete_documents_on_ticket_delete is true' do
      template = DocumentTemplate.new(
        name: 'Test Template',
        workspace_id: workspace.display_id,
        configs: { 'delete_documents_on_ticket_delete' => true }
      )
      expect(template.delete_documents_on_ticket_delete).to be true
    end

    it 'returns false when delete_documents_on_ticket_delete is false' do
      template = DocumentTemplate.new(
        name: 'Test Template',
        workspace_id: workspace.display_id,
        configs: { 'delete_documents_on_ticket_delete' => false }
      )
      expect(template.delete_documents_on_ticket_delete).to be false
    end
  end

  describe 'page layout accessors' do
    let(:workspace) { Workspace.current || create_workspace }

    describe '#signature_info (lines 149-151)' do
      it 'returns empty array when configs signature_info is nil' do
        template = DocumentTemplate.new(
          name: 'Test Template',
          workspace_id: workspace.display_id,
          configs: {}
        )
        expect(template.signature_info).to eq([])
      end

      it 'returns stored signature_info when present' do
        sig_info = [{ 'name' => 'Signee1', 'order' => 0 }]
        template = DocumentTemplate.new(
          name: 'Test Template',
          workspace_id: workspace.display_id,
          configs: { 'signature_info' => sig_info }
        )
        expect(template.signature_info).to eq(sig_info)
      end
    end

    describe '#page_layout' do
      it 'returns empty hash when configs page_layout is nil' do
        template = DocumentTemplate.new(
          name: 'Test Template',
          workspace_id: workspace.display_id,
          configs: {}
        )
        expect(template.page_layout).to eq({})
      end

      it 'returns stored page_layout when present' do
        template = DocumentTemplate.new(
          name: 'Test Template',
          workspace_id: workspace.display_id,
          configs: { 'page_layout' => { 'total_pages' => 2, 'page_dimensions' => { '1' => { 'width' => 612, 'height' => 792 } } } }
        )
        expect(template.page_layout).to eq('total_pages' => 2, 'page_dimensions' => { '1' => { 'width' => 612, 'height' => 792 } })
      end

      it 'returns total_pages from page_layout when present' do
        template = DocumentTemplate.new(
          name: 'Test Template',
          workspace_id: workspace.display_id,
          configs: { 'page_layout' => { 'total_pages' => 3 } }
        )
        expect(template.page_layout['total_pages']).to eq(3)
      end
    end

    describe '#page_dimensions' do
      it 'returns empty hash when page_layout has no page_dimensions' do
        template = DocumentTemplate.new(
          name: 'Test Template',
          workspace_id: workspace.display_id,
          configs: {}
        )
        expect(template.page_dimensions).to eq({})
      end

      it 'returns page_dimensions from page_layout when present' do
        dims = { '1' => { 'width' => 612, 'height' => 792 }, '2' => { 'width' => 612, 'height' => 792 } }
        template = DocumentTemplate.new(
          name: 'Test Template',
          workspace_id: workspace.display_id,
          configs: { 'page_layout' => { 'page_dimensions' => dims } }
        )
        expect(template.page_dimensions).to eq(dims)
      end
    end

    describe '#page_dimension' do
      it 'returns nil when page_number has no dimensions' do
        template = DocumentTemplate.new(
          name: 'Test Template',
          workspace_id: workspace.display_id,
          configs: { 'page_layout' => { 'page_dimensions' => { '1' => { 'width' => 612 } } } }
        )
        expect(template.page_dimension(2)).to be_nil
      end

      it 'returns dimensions for page number as string or integer' do
        dim = { 'width' => 612, 'height' => 792 }
        template = DocumentTemplate.new(
          name: 'Test Template',
          workspace_id: workspace.display_id,
          configs: { 'page_layout' => { 'page_dimensions' => { '1' => dim } } }
        )
        expect(template.page_dimension(1)).to eq(dim)
        expect(template.page_dimension('1')).to eq(dim)
      end
    end

    describe '#coordinate_system' do
      it 'returns empty hash when configs coordinate_system is nil' do
        template = DocumentTemplate.new(
          name: 'Test Template',
          workspace_id: workspace.display_id,
          configs: {}
        )
        expect(template.coordinate_system).to eq({})
      end

      it 'returns stored coordinate_system when present' do
        template = DocumentTemplate.new(
          name: 'Test Template',
          workspace_id: workspace.display_id,
          configs: { 'coordinate_system' => { 'origin' => 'top_left' } }
        )
        expect(template.coordinate_system).to eq('origin' => 'top_left')
      end
    end
  end

  describe '#extract_and_store_page_dimensions_from_pdf' do
    let(:workspace) { Workspace.current || create_workspace }

    it 'returns false when pdf_attachment is nil' do
      template = DocumentTemplate.new(
        name: 'Test Template',
        workspace_id: workspace.display_id
      )
      expect(template.extract_and_store_page_dimensions_from_pdf(nil)).to be false
    end

    it 'returns false when pdf_attachment is blank' do
      template = DocumentTemplate.new(
        name: 'Test Template',
        workspace_id: workspace.display_id
      )
      expect(template.extract_and_store_page_dimensions_from_pdf(double(blank?: true, present?: false))).to be false
    end

    it 'sets page_layout and coordinate_system and returns true when extractor returns data' do
      page_layout_data = { 'total_pages' => 2, 'page_dimensions' => { '1' => { 'width' => 612, 'height' => 792 } } }
      pdf_attachment = double('Attachment', present?: true)
      allow(DocumentGenerator::Services::PdfPageDimensionExtractor).to receive(:extract_from_attachment).with(pdf_attachment).and_return(page_layout_data)
      allow(Rails.logger).to receive(:tagged).with('PAGE_DIMENSION_EXTRACTION').and_yield
      allow(Rails.logger).to receive(:info)

      template = DocumentTemplate.new(
        name: 'Test Template',
        workspace_id: workspace.display_id
      )
      result = template.extract_and_store_page_dimensions_from_pdf(pdf_attachment)

      expect(result).to be true
      expect(template.page_layout).to eq(page_layout_data)
      expect(template.coordinate_system).to eq(origin: 'top_left', unit: 'pt')
    end

    it 'returns false and logs warn when extractor returns nil' do
      pdf_attachment = double('Attachment', present?: true)
      allow(DocumentGenerator::Services::PdfPageDimensionExtractor).to receive(:extract_from_attachment).with(pdf_attachment).and_return(nil)
      allow(Rails.logger).to receive(:tagged).with('PAGE_DIMENSION_EXTRACTION').and_yield
      allow(Rails.logger).to receive(:warn)

      template = DocumentTemplate.new(
        name: 'Test Template',
        workspace_id: workspace.display_id
      )
      result = template.extract_and_store_page_dimensions_from_pdf(pdf_attachment)

      expect(result).to be false
    end

    it 'returns false and calls ErrorHandler when extractor raises' do
      pdf_attachment = double('Attachment', present?: true)
      error = StandardError.new('extract failed')
      allow(DocumentGenerator::Services::PdfPageDimensionExtractor).to receive(:extract_from_attachment).with(pdf_attachment).and_raise(error)
      allow(Result::ErrorHandler).to receive(:call).with(error, silent: true, context: /PAGE_DIMENSION_EXTRACTION template_id:/)

      template = DocumentTemplate.new(
        name: 'Test Template',
        workspace_id: workspace.display_id
      )
      result = template.extract_and_store_page_dimensions_from_pdf(pdf_attachment)

      expect(result).to be false
      expect(Result::ErrorHandler).to have_received(:call).with(error, silent: true, context: /PAGE_DIMENSION_EXTRACTION template_id:/)
    end
  end

  describe '#placeholders_changed?' do
    let(:workspace) { Workspace.current || create_workspace }

    before_all do
      @account = Account.current
    end

    after(:each) do
      DocumentTemplate.where('name LIKE ?', 'Placeholders Test%').destroy_all
    end

    # placeholders_changed? uses configs_previously_was, which is only populated after a save.
    # Tests exercise it after update! so configs_previously_was reflects the prior committed value.

    it 'returns false when placeholders have not changed' do
      template = build_doc_template(
        name: "Placeholders Test #{rand(1000)}",
        workspace_id: workspace.display_id,
        state: :active,
        attachment: true,
        configs: { placeholders: [{ 'name' => 'field1', 'type' => 'text' }] }
      )
      template.update!(configs: { 'placeholders' => [{ 'name' => 'field1', 'type' => 'text' }] })

      expect(template.placeholders_changed?).to be false
    end

    it 'returns false when only non-placeholder config fields change' do
      template = build_doc_template(
        name: "Placeholders Test #{rand(1000)}",
        workspace_id: workspace.display_id,
        state: :active,
        attachment: true,
        configs: { placeholders: [{ 'name' => 'field1', 'type' => 'text' }] }
      )
      template.update!(configs: { 'placeholders' => [{ 'name' => 'field1', 'type' => 'text' }], 'signature_info' => [{ 'signer' => 'new' }] })

      expect(template.placeholders_changed?).to be false
    end

    it 'returns true when placeholders are added' do
      template = build_doc_template(
        name: "Placeholders Test #{rand(1000)}",
        workspace_id: workspace.display_id,
        state: :active,
        attachment: true,
        configs: { placeholders: [{ 'name' => 'field1', 'type' => 'text' }] }
      )
      template.update!(configs: { 'placeholders' => [{ 'name' => 'field1', 'type' => 'text' }, { 'name' => 'field2', 'type' => 'text' }] })

      expect(template.placeholders_changed?).to be true
    end

    it 'returns true when placeholders are removed' do
      template = build_doc_template(
        name: "Placeholders Test #{rand(1000)}",
        workspace_id: workspace.display_id,
        state: :active,
        attachment: true,
        configs: { placeholders: [{ 'name' => 'field1', 'type' => 'text' }, { 'name' => 'field2', 'type' => 'text' }] }
      )
      template.update!(configs: { 'placeholders' => [{ 'name' => 'field1', 'type' => 'text' }] })

      expect(template.placeholders_changed?).to be true
    end

    it 'returns true when placeholders are modified' do
      template = build_doc_template(
        name: "Placeholders Test #{rand(1000)}",
        workspace_id: workspace.display_id,
        state: :active,
        attachment: true,
        configs: { placeholders: [{ 'name' => 'field1', 'type' => 'text' }] }
      )
      template.update!(configs: { 'placeholders' => [{ 'name' => 'field1', 'type' => 'number' }] })

      expect(template.placeholders_changed?).to be true
    end

    it 'returns true when placeholders change from empty to non-empty' do
      template = build_doc_template(
        name: "Placeholders Test #{rand(1000)}",
        workspace_id: workspace.display_id,
        state: :active,
        attachment: true,
        configs: { placeholders: [] }
      )
      template.update!(configs: { 'placeholders' => [{ 'name' => 'new_field', 'type' => 'text' }] })

      expect(template.placeholders_changed?).to be true
    end

    it 'returns true when placeholders change from non-empty to empty' do
      template = build_doc_template(
        name: "Placeholders Test #{rand(1000)}",
        workspace_id: workspace.display_id,
        state: :active,
        attachment: true,
        configs: { placeholders: [{ 'name' => 'field1', 'type' => 'text' }] }
      )
      template.update!(configs: { 'placeholders' => [] })

      expect(template.placeholders_changed?).to be true
    end
  end
end
