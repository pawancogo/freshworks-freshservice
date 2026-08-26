# frozen_string_literal: true
require_relative '../../../spec_helper'
require_relative '../../../helpers/translations/download_helper'
require_relative '../../../../../../components/multi_lingual/spec/helpers/multi_lingual/translations_helper'

describe ServiceCatalog::Translations::UploadService, 'Service Catalog Upload Translation' do

  include ::Catalog::ItemHelper
  include SharedFieldsHelper
  include WorkspacesHelper

  before { @agent.make_current }
  before_all do
      @account.make_current
      @base_dir = Dir.mktmpdir
      # @workspace = create_workspace(:state => Workspace::WORKSPACE_STATE[:active], :primary => false)
    end

  before(:each) do
    @primary_ws = Workspace.primary_workspace
    @primary_ws.make_current
  end

  context 'Upload Translations for all items' do
    it 'should parse and upload contents' do
      category = create_service_category(nil, workspace_id: @primary_ws.display_id )
      item = create_service_item_with_all_custom_fields(category.id, { workspace_id: @primary_ws.display_id })
      file_meta = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:master_download], language_entity: nil ).call
      test_file_path = File.join(@base_dir, 'upload_translations.yml')
      File.open(test_file_path, 'wb') { |file| file.write(file_meta[1]) }
      file = File.new(test_file_path)
      language_entity = @primary_ws.language_mappings.build(language: 'fr', module_type: 'service_catalog', updated_by: @agent.id)
      language_entity.save
      attachment = language_entity.attachments.build(content: file, description: Faker::Lorem.characters(number: 10), account_id: @account.id)
      attachment.save!
      upload_handler = ServiceCatalog::Translations::UploadService.new(parsed_yaml_data: file_meta[1].deep_stringify_keys, language_entity: language_entity)
      upload_handler.call
      expect(@primary_ws.translations.where(entity_type: 'Catalog::Category')).to be_present
      @primary_ws.catalog_items.each do |_catalog_item|
        expect(item.translations.where(language: language_entity.language)).to be_present
      end
      FileUtils.rm_f(test_file_path)
    end
  end

  context 'Translations with shard fields' do
    it 'should parse and upload contents with shared fields content' do
      form_setup
      category = create_service_category(nil, workspace_id: Workspace.current.display_id )
      item = create_service_item(category.id, { workspace_id: Workspace.current.display_id })
      @form.fields.each { |field| link_shared_field(@form, item, field) }
      language_entity = Workspace.current.language_mappings.build(language: 'fr', module_type: 'service_catalog', updated_by: @agent.id)
      language_entity.updated_by = @agent.id
      language_entity.save!
      I18n.locale = :fr
      current_user.update(language: 'fr')
      file_meta = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:master_download], language_entity: language_entity ).call
      translation_field_types = [:label, :placeholder, :choices, :translated_content]
      file_meta[1][:SHARED_FIELDS].each { |_fld_display_name, fld_hsh| translation_field_types.each { |field_key| (field_key == :translated_content && fld_hsh[:content].present?) ? fld_hsh[field_key] = "#{fld_hsh[:content]} TEST CUSTOM LANG" : fld_hsh[field_key].each { |key, _val| fld_hsh[field_key][key] = "#{key} TEST CUSTOM LANG" } } }
      test_file_path = File.join(@base_dir, 'upload_translations.yml')
      File.open(test_file_path, 'wb') { |file| file.write(file_meta[1]) }
      file = File.new(test_file_path)
      attachment = language_entity.attachments.build(content: file, description: Faker::Lorem.characters(number: 10), account_id: @account.id)
      attachment.save!
      upload_handler = ServiceCatalog::Translations::UploadService.new(parsed_yaml_data: file_meta[1].deep_stringify_keys, language_entity: language_entity)
      upload_handler.call
      ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:master_download], language_entity: language_entity ).call
      expect(Workspace.current.translations.where(workspace_id: @workspace_id, entity_type: 'ServiceCatalog::ReferenceForm', language_mapping_id: language_entity.id).first).to be_present
      translated_fields = item.all_agent_fields(true)
      translated_values = []
      translated_fields.each do |field|
        translated_values << field.label
        translated_values << field.translated_placeholder
        field.choices.size > 0 && field.choices.map { |choice| translated_values << choice.value }
      end
      translated_values.flatten.each do |value|
        expect(value.end_with?('TEST CUSTOM LANG')).to be(true) if value != ''
      end
      FileUtils.rm_f(test_file_path)
    end

    it 'should parse and upload contents with shared fields content and retain the child translations' do
      form_setup
      category = create_service_category(nil, workspace_id: Workspace.current.display_id )
      item = create_service_item(category.id, { workspace_id: Workspace.current.display_id })
      @form.fields.each { |field| link_shared_field(@form, item, field) }
      language_entity = Workspace.current.language_mappings.build(language: 'fr', module_type: 'service_catalog', updated_by: @agent.id)
      language_entity.updated_by = @agent.id
      language_entity.save!
      I18n.locale = :fr
      current_user.update(language: 'fr')
      file_meta = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:master_download], language_entity: language_entity ).call
      translation_field_types = [:label, :placeholder, :choices, :translated_content]
      file_meta[1][:SHARED_FIELDS].each { |_fld_display_name, fld_hsh| translation_field_types.each { |field_key| (field_key == :translated_content && fld_hsh[:content].present?) ? fld_hsh[field_key] = "#{fld_hsh[:content]} TEST CUSTOM LANG" : fld_hsh[field_key].each { |key, _val| fld_hsh[field_key][key] = "#{key} TEST CUSTOM LANG" } } }
      file_meta[1][:SERVICE_ITEMS].each { |_key, val| val['custom_fields'].each { |_fld_display_name, fld_hsh| translation_field_types.each { |field_key| (field_key.to_s == 'translated_content' && fld_hsh['content'].present?) ? fld_hsh[field_key.to_s] = "#{fld_hsh['content']} TEST CUSTOM CHILD TRANSLATIONS" : fld_hsh[field_key.to_s].each { |key, _val| fld_hsh[field_key.to_s][key] = "#{key} TEST CUSTOM CHILD TRANSLATIONS" } } } }
      test_file_path = File.join(@base_dir, 'upload_translations.yml')
      File.open(test_file_path, 'wb') { |file| file.write(file_meta[1]) }
      file = File.new(test_file_path)
      attachment = language_entity.attachments.build(content: file, description: Faker::Lorem.characters(number: 10), account_id: @account.id)
      attachment.save!
      upload_handler = ServiceCatalog::Translations::UploadService.new(parsed_yaml_data: file_meta[1].deep_stringify_keys, language_entity: language_entity)
      upload_handler.call
      expect(Workspace.current.translations.where(workspace_id: @workspace_id, entity_type: 'ServiceCatalog::ReferenceForm', language_mapping_id: language_entity.id).first).to be_present
      translated_fields = item.all_agent_fields(true)
      translated_values = []
      translated_fields.each do |field|
        translated_values << field.translated_label
        translated_values << field.translated_placeholder if field.translated_placeholder.present?
        field.choices.size > 0 && field.choices.map { |choice| translated_values << choice.value }
      end
      translated_values.flatten.each do |value|
        expect(value.end_with?('TEST CUSTOM CHILD TRANSLATIONS')).to be(true) if value != ''
      end
      FileUtils.rm_f(test_file_path)
    end

    it 'should parse and upload contents without shared fields content and return translation_context if shared_fields translations empty' do
      form_setup
      category = create_service_category(nil, workspace_id: Workspace.current.display_id )
      item = create_service_item(category.id, { workspace_id: Workspace.current.display_id })
      @form.fields.each { |field| link_shared_field(@form, item, field) }
      language_entity = Workspace.current.language_mappings.build(language: 'fr', module_type: 'service_catalog', updated_by: @agent.id)
      language_entity.updated_by = @agent.id
      language_entity.save!
      I18n.locale = :fr
      current_user.update(language: 'fr')
      file_meta = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:master_download], language_entity: language_entity ).call
      [:label, :placeholder, :choices, :translated_content]
      file_meta[1].delete(:SHARED_FIELDS)
      test_file_path = File.join(@base_dir, 'upload_translations.yml')
      File.open(test_file_path, 'wb') { |file| file.write(file_meta[1]) }
      file = File.new(test_file_path)
      attachment = language_entity.attachments.build(content: file, description: Faker::Lorem.characters(number: 10), account_id: @account.id)
      attachment.save!
      upload_handler = ServiceCatalog::Translations::UploadService.new(parsed_yaml_data: file_meta[1].deep_stringify_keys, language_entity: language_entity)
      upload_handler.call
      translation_context = item.get_translation(user_language: language_entity.language)
      translation_context = ::Catalog::SharedFieldsMultiLingual::SharedFieldsTranslations.new().shared_fields_translation_context(translation_context, language_entity.language) unless translation_context.nil?
      expect(translation_context).to be_present
      translation_context = item.get_translation(user_language: language_entity.language)
      MultiLingual::TranslatedFieldData.find_by(workspace_id: Workspace.current.display_id, entity_id: @form.id, entity_type: 'ServiceCatalog::ReferenceForm')&.destroy
      translation_context = ::Catalog::SharedFieldsMultiLingual::SharedFieldsTranslations.new().shared_fields_translation_context(translation_context, language_entity.language) unless translation_context.nil?
      expect(translation_context).to be_present
      FileUtils.rm_f(test_file_path)
    end

    it 'should parse and upload contents without custom fields content and return translation_context' do
      form_setup
      category = create_service_category(nil, workspace_id: Workspace.current.display_id )
      item = create_service_item(category.id, { workspace_id: Workspace.current.display_id })
      @form.fields.each { |field| link_shared_field(@form, item, field) }
      language_entity = Workspace.current.language_mappings.build(language: 'fr', module_type: 'service_catalog', updated_by: @agent.id)
      language_entity.updated_by = @agent.id
      language_entity.save!
      I18n.locale = :fr
      current_user.update(language: 'fr')
      file_meta = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:master_download], language_entity: language_entity ).call
      [:label, :placeholder, :choices, :translated_content]
      file_meta[1][:SERVICE_ITEMS][item.display_id].delete(:custom_fields)
      test_file_path = File.join(@base_dir, 'upload_translations.yml')
      File.open(test_file_path, 'wb') { |file| file.write(file_meta[1]) }
      file = File.new(test_file_path)
      attachment = language_entity.attachments.build(content: file, description: Faker::Lorem.characters(number: 10), account_id: @account.id)
      attachment.save!
      upload_handler = ServiceCatalog::Translations::UploadService.new(parsed_yaml_data: file_meta[1].deep_stringify_keys, language_entity: language_entity)
      upload_handler.call
      translation_context = item.get_translation(user_language: language_entity.language)
      ::Catalog::SharedFieldsMultiLingual::SharedFieldsTranslations.new().shared_fields_translation_context(translation_context, language_entity.language) unless translation_context.nil?
      expect(translation_context).to be_present
      FileUtils.rm_f(test_file_path)
    end

    it 'should download with shared field content' do
      form_setup
      @form.create_field type: 1024, label: Faker::Name.name, required: false, field_options: { content_name: Faker::Lorem.sentence(word_count: 8) }
      language_entity = Workspace.current.language_mappings.build(language: 'fr', module_type: 'service_catalog', updated_by: @agent.id)
      language_entity.updated_by = @agent.id
      language_entity.save!
      file_meta = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:master_download], language_entity: language_entity ).call
      expect(file_meta[1][:SHARED_FIELDS]).to be_present
    end

    it 'should store shared field content in DB' do
      form_setup
      category = create_service_category(nil, workspace_id: Workspace.current.display_id )
      create_service_item(category.id, { workspace_id: Workspace.current.display_id })
      @form.create_field type: 1024, label: Faker::Name.name, required: false, field_options: { content_name: Faker::Lorem.sentence(word_count: 8) }
      language_entity = Workspace.current.language_mappings.build(language: 'fr', module_type: 'service_catalog', updated_by: @agent.id)
      language_entity.updated_by = @agent.id
      language_entity.save!
      file_meta = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:master_download], language_entity: language_entity ).call
      translation_field_types = [:label, :placeholder, :choices, :translated_content]
      file_meta[1][:SHARED_FIELDS].each { |_fld_display_name, fld_hsh| translation_field_types.each { |field_key| (field_key == :translated_content && fld_hsh[:content].present?) ? fld_hsh[field_key] = "#{fld_hsh[:content]} TEST CUSTOM LANG" : fld_hsh[field_key].each { |key, _val| fld_hsh[field_key][key] = "#{key} TEST CUSTOM LANG" } } }
      test_file_path = File.join(@base_dir, 'upload_translations.yml')
      File.open(test_file_path, 'wb') { |file| file.write(file_meta[1]) }
      file = File.new(test_file_path)
      attachment = language_entity.attachments.build(content: file, description: Faker::Lorem.characters(number: 10), account_id: @account.id)
      attachment.save!
      upload_handler = ServiceCatalog::Translations::UploadService.new(parsed_yaml_data: file_meta[1].deep_stringify_keys, language_entity: language_entity)
      upload_handler.call
      expect(Workspace.current.translations.where(workspace_id: @workspace_id, entity_type: 'ServiceCatalog::ReferenceForm', language_mapping_id: language_entity.id).first).to be_present
      FileUtils.rm_f(test_file_path)
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Partial shared-fields upload merges into the existing master JSON instead of replacing it (FS-360482)
    # Impact: Prevents silent data loss of previously translated shared fields when customers upload outdated/subset translations
    it 'preserves previously translated shared-field keys when a partial upload arrives' do
      form_setup
      create_service_item(create_service_category(nil, workspace_id: Workspace.current.display_id).id, { workspace_id: Workspace.current.display_id })
      language_entity = Workspace.current.language_mappings.build(language: 'fr', module_type: 'service_catalog', updated_by: @agent.id)
      language_entity.save!

      full_payload = {
        'SHARED_FIELDS' => {
          'shared_field_a' => { 'label' => { 'Field A' => 'Champ A' } },
          'shared_field_b' => { 'label' => { 'Field B' => 'Champ B' } }
        }
      }
      ServiceCatalog::Translations::UploadService.new(parsed_yaml_data: full_payload, language_entity: language_entity).call

      partial_payload = {
        'SHARED_FIELDS' => {
          'shared_field_a' => { 'label' => { 'Field A' => 'Champ A modifié' } }
        }
      }
      ServiceCatalog::Translations::UploadService.new(parsed_yaml_data: partial_payload, language_entity: language_entity).call

      stored = Workspace.current.translations.find_by(
        entity_id: @form.id,
        entity_type: 'ServiceCatalog::ReferenceForm',
        language_mapping_id: language_entity.id
      ).translated_values

      expect(stored['shared_field_a']['label']['Field A']).to eq('Champ A modifié')
      expect(stored.key?('shared_field_b')).to be(true)
      expect(stored['shared_field_b']['label']['Field B']).to eq('Champ B')
    end

    # Classification: High Importance
    # Type: Edge Case
    # Scenario: Upload payload without a SHARED_FIELDS block must be a clean no-op (FS-360482 secondary guard fix)
    # Impact: Prevents NoMethodError when uploading category/item-only translations and avoids whole-file upload failure
    it 'is a no-op when the upload payload omits SHARED_FIELDS entirely' do
      form_setup
      language_entity = Workspace.current.language_mappings.build(language: 'fr', module_type: 'service_catalog', updated_by: @agent.id)
      language_entity.save!

      seed_payload = {
        'SHARED_FIELDS' => {
          'shared_field_keep' => { 'label' => { 'Keep' => 'Garder' } }
        }
      }
      ServiceCatalog::Translations::UploadService.new(parsed_yaml_data: seed_payload, language_entity: language_entity).call

      payload_without_shared_fields = { 'SERVICE_CATEGORIES' => {} }
      expect do
        ServiceCatalog::Translations::UploadService.new(parsed_yaml_data: payload_without_shared_fields, language_entity: language_entity).call
      end.not_to raise_error

      stored = Workspace.current.translations.find_by(
        entity_id: @form.id,
        entity_type: 'ServiceCatalog::ReferenceForm',
        language_mapping_id: language_entity.id
      ).translated_values

      expect(stored['shared_field_keep']['label']['Keep']).to eq('Garder')
    end

    def form_setup
      workspace_setup if @workspace_id.nil?
      update_reference_form
      add_shared_fields(@form)
    end

    def workspace_setup
      new_workspace = create_workspace(name: 'IT Equivalent', template_type: :it)
      new_workspace.make_current
      @workspace_id = new_workspace.display_id
      allow_any_instance_of(User).to receive(:user_workspaces_exclude_global).and_return([new_workspace])
    end

    def update_reference_form
      @account = Account.current
      Workspace.current.build_service_catalog_reference_form(name: 'Service Catalog Reference Form', active: true) if Workspace.current.service_catalog_reference_form.blank?
      @form = Workspace.current.service_catalog_reference_form
      @form.save
      @form
    end

    def add_shared_fields(reference_form)
      drop_down_shared_fields(reference_form)
      text_input_shared_fields(reference_form)
      reference_form.create_field type: 1007, **construct_create_field_params(field_type: :custom_date_time)
      reference_form.create_field type: 1021, **construct_create_field_params(field_type: :custom_big_number)
      reference_form.create_field type: 1009, **construct_create_field_params(field_type: :custom_url)
    end

    def drop_down_shared_fields(reference_form)
      custom_drop_down_params = construct_create_field_params(field_type: :custom_dropdown)
      custom_drop_down_params[:type] = 1003
      reference_form.create_field custom_drop_down_params
      reference_form.create_field type: 1003, label: Faker::Name.name, placeholder: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_multi_select_dropdown, workspace_id: @form.workspace_id, position: 1)[:field_options]
      reference_form.create_field type: 1003, label: Faker::Name.name, placeholder: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_nested_field, workspace_id: reference_form.workspace_id, position: 2, two_levels: true)[:field_options]
      reference_form.create_field type: 1019, label: Faker::Name.name, placeholder: Faker::Name.name, required: false
    end

    def text_input_shared_fields(reference_form)
      reference_form.create_field type: 1008, label: Faker::Name.name, required: false
      reference_form.create_field type: 1010, **construct_create_field_params(field_type: :custom_decimal)
      reference_form.create_field type: 1024, **construct_create_field_params(field_type: :custom_static_rich_text)
      reference_form.create_field type: 1001, **construct_create_field_params(field_type: :custom_text)
    end
  end
end
