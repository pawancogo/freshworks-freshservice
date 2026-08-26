# frozen_string_literal: true

require_relative('../../../spec_helper')
require_relative '../../../../../../components/multi_lingual/spec/helpers/multi_lingual/translations_helper'

describe InstanceManagement::Modules::ServiceCatalogMultiLingualConfiguration, instance_management: true do

  include MultiLingual::TranslationsHelper
  include ::Catalog::ItemHelper

  let(:im_sr_object) { InstanceManagement::Modules::ServiceCatalogMultiLingualConfiguration.new }

  before { @agent.make_current }
  before_all do
    @account.make_current
    @workspace = Workspace.primary_workspace
    @workspace.make_current
    @workspace.language_mappings.destroy_all
    @workspace.translations.destroy_all
    category = create_service_category(nil, workspace_id: @workspace.display_id )
    @catalog_item = create_service_item_with_all_custom_fields(category.id, { workspace_id: @workspace.display_id })
    @agent.make_current
    @language_entity = create_language_mapping( { workspace_id: @workspace.display_id,
      lang_code: 'ko',
      module_type: 'service_catalog',
      updated_by: @agent.id,
      status: 4
    })
    file_meta = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:master_download], language_entity: nil ).call
    ServiceCatalog::Translations::UploadService.new(parsed_yaml_data: file_meta[1].deep_stringify_keys, language_entity: @language_entity).call
  end

  before(:each) do
    allow_any_instance_of(Account).to receive(:supported_languages).and_return(['uk'])
    @target_workspace = @target_account.workspaces.primary_workspace
  end

  it_should_behave_like :ConfigurationActions, {module_name: 'ServiceCatalogMultiLingualConfiguration', _partial_status: false, _dependencies: false, global: false, run_common_api_name_cases: false}

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  describe '#export' do
    it 'renders the model as a hash' do
      module_handler = described_class.new
      res = module_handler.safe_send(:export, @language_entity)
      expected_keys = [:language, :module_type, :status, :translations]
      expect(res.keys).to eq(expected_keys)
      expected_translation_keys = [:language, :translated_values, :outdated, :entity_type, :entity_api_name]
      res[:translations].each do |translation|
        expect(translation.keys).to eq(expected_translation_keys)
      end
    end
  end

  describe '#find_configs_by_api_names' do
    it 'returns objects by api names' do
      @workspace.make_current
      @account.make_current
      result = im_sr_object.send(:find_configs_by_api_names, [@language_entity.api_name])
      expect(result[@language_entity.api_name]).to eq(@language_entity)
    end
  end

  describe '#construct_hyperlink' do
    it 'constructs the correct hyperlink' do
      result = im_sr_object.send(:construct_hyperlink, @language_entity)
      expect(result).to eq("/ws/#{@language_entity.workspace_id}/a/admin/catalog-items/manage-translation")
    end
  end

  describe '#fallback_url' do
    it 'constructs fallback_url' do
      result = im_sr_object.send(:fallback_url, @language_entity.workspace_id)
      expect(result).to eq("/ws/#{@language_entity.workspace_id}/a/admin/catalog-items/manage-translation")
    end
  end

  describe '#validate_language' do
    it 'should throw exception when target account doesnt have supported languages' do
      begin
        allow_any_instance_of(Account).to receive(:supported_languages).and_return(['cs'])
        im_sr_object.safe_send(:validate_language, 'service_catalog::fr')
        rescue => e
          expect(e.message).to eq('This language does not exist in the target instance. It needs to be added before sync.')
      end
    end

    it 'should throw exception when target account has different primary language' do
      begin
        im_sr_object.safe_send(:validate_language, 'service_catalog::en')
      rescue => e
        expect(e.message).to eq('Default languages differ between Source and Target Instance. Please ensure consistency before syncing.')
      end
    end
  end

  describe '#import_translated_field_data' do
    it 'Should not process translation when respective catalog item not present in target instance' do
      new_language_entity = create_language_mapping( { workspace_id: @workspace.display_id,
      lang_code: 'vi',
      module_type: 'service_catalog',
      updated_by: @agent.id,
      status: 4
    })
      file_meta = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:master_download], language_entity: nil ).call
      ServiceCatalog::Translations::UploadService.new(parsed_yaml_data: file_meta[1].deep_stringify_keys, language_entity: new_language_entity).call
      export_hash = MultiLingual::LanguageMappingBlueprint.render_as_hash(new_language_entity, view: :config_export)
      translated_data_hash = export_hash.delete(:translations)
      translated_data_hash << { entity_type: 'multi-lingual'}
      translated_data_hash[1][:entity_api_name] = "#{translated_data_hash[1][:entity_api_name]}_updated"
      translate_obj = new_language_entity.translations.detect { |x| x.entity_type.eql?('Catalog::Item') }
      entity = translate_obj.entity
      translate_obj.destroy
      im_sr_object.safe_send(:import_translated_field_data, translated_data_hash, new_language_entity)
      expect(new_language_entity.translations.where(entity_id: entity.id, entity_type: entity.class.name )).to eq([])
    end
  end

  describe '#shared fields support' do
    before_all do
      @reference_form = @workspace.service_catalog_reference_form
      if @reference_form.nil?
        @workspace.build_service_catalog_reference_form(name: 'Service Catalog Reference Form', active: true)
        @workspace.service_catalog_reference_form.save
        @reference_form = @workspace.service_catalog_reference_form
      end
      @reference_form.create_field type: 1008, label: Faker::Name.name, required: false
      @new_language_entity = create_language_mapping( { workspace_id: @workspace.display_id,
      lang_code: 'uk',
      module_type: 'service_catalog',
      updated_by: @agent.id,
      status: 4
      })
    end

    it 'Verify shared fields key in downloaded file' do
      file_meta = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:master_download], language_entity: nil ).call
      expect(file_meta[1][:SHARED_FIELDS]).to_not be(nil)
    end

    it 'Verify shared fields translations in DB' do
      file_meta = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:master_download], language_entity: nil ).call
      translation_field_types = [:label, :placeholder, :choices, :translated_content]
      file_meta[1][:SHARED_FIELDS].each { |_fld_display_name, fld_hsh| translation_field_types.each { |field_key| (field_key == :translated_content && fld_hsh[:content].present?) ? fld_hsh[field_key] = "#{fld_hsh[:content]} TEST CUSTOM LANG" : fld_hsh[field_key].each { |key, _val| fld_hsh[field_key][key] = "#{key} TEST CUSTOM LANG" } } }
      ServiceCatalog::Translations::UploadService.new(parsed_yaml_data: file_meta[1].deep_stringify_keys, language_entity: @new_language_entity).call
      expect(Workspace.current.translations.where(workspace_id: @workspace.display_id, entity_type: 'ServiceCatalog::ReferenceForm', language_mapping_id: @new_language_entity.id).first).to be_present
    end

    it 'Should process translation with shared fields when respective catalog item present in target instance' do
      shared_field = @reference_form.fields.first
      field_params = { label: shared_field.label, placeholder: shared_field.placeholder || '', type: shared_field.type, derived: true, reference: { form_id: @reference_form.service_form_id, field_id: shared_field.id }, field_options: { **shared_field.field_options } }
      @catalog_item.create_field field_params
      @catalog_item.save
      file_meta = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:master_download], language_entity: nil ).call
      translation_field_types = [:label, :placeholder, :choices, :translated_content]
      file_meta[1][:SHARED_FIELDS].each { |_fld_display_name, fld_hsh| translation_field_types.each { |field_key| (field_key == :translated_content && fld_hsh[:content].present?) ? fld_hsh[field_key] = "#{fld_hsh[:content]} TEST CUSTOM LANG SANDBOX" : fld_hsh[field_key].each { |key, _val| fld_hsh[field_key][key] = "#{key} TEST CUSTOM LANG SANDBOX" } } }
      ServiceCatalog::Translations::UploadService.new(parsed_yaml_data: file_meta[1].deep_stringify_keys, language_entity: @new_language_entity).call
      export_hash = MultiLingual::LanguageMappingBlueprint.render_as_hash(@new_language_entity, view: :config_export)
      translated_data_hash = export_hash.delete(:translations)
      translate_obj = @new_language_entity.translations.detect { |x| x.entity_type.eql?('ServiceCatalog::ReferenceForm') }
      entity = translate_obj.entity
      im_sr_object.safe_send(:import_translated_field_data, translated_data_hash, @new_language_entity)
      db_records = @new_language_entity.translations.where(entity_id: entity.id, entity_type: entity.class.name )
      expect(db_records).to_not be(nil)
      expect(db_records.first.translated_values[shared_field.multilingual_display_name]['label'][shared_field.label].ends_with?('TEST CUSTOM LANG SANDBOX')).to be(true)
    end
  end

  private

  def expected_keys
    %i[language module_type status translations]
  end

  def successful_import_model
    new_model_data_from_source
  end

  def new_model_data_from_source
    # Instance config rows and translation services are scoped to source + its workspace.
    # spec_helper's before(:each) resets Account.current / Workspace.current from the prior example,
    # so we must establish source context here and leave Account.current as @source_account so
    # ConfigurationActions' find on Account.current matches where after_commit wrote instance_configurations.
    saved_spec_account = @account
    @source_account.make_current
    ActsAsTenant.current_tenant = @source_account if defined?(ActsAsTenant)
    @source_workspace.make_current
    @account = @source_account
    @new_language_entity = create_language_mapping({
      workspace_id: @source_workspace.display_id,
      lang_code: 'uk',
      module_type: 'service_catalog',
      updated_by: @agent.id,
      status: MultiLingual::CommonConstants::UPLOAD_FILE_STATUS[:uploaded]
    })
    file_meta = ServiceCatalog::Translations::DownloadService.new(
      download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:master_download],
      language_entity: nil
    ).call
    ServiceCatalog::Translations::UploadService.new(
      parsed_yaml_data: file_meta[1].deep_stringify_keys,
      language_entity: @new_language_entity
    ).call
    @account = saved_spec_account
    @source_account.make_current
    ActsAsTenant.current_tenant = @source_account if defined?(ActsAsTenant)
    @source_workspace.make_current
    @new_language_entity
  end

  def model_for_api_name(name = Faker::Name.name)
    create_language_mapping( { workspace_id: @workspace.display_id,
        lang_code: 'th',
        module_type: 'service_catalog',
        updated_by: @agent.id,
        status: 4
      })
  end
end
