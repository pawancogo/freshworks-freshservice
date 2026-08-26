# frozen_string_literal: true
require_relative '../../../spec_helper'
require_relative '../../../helpers/translations/download_helper'
require_relative '../../../../../../components/multi_lingual/spec/helpers/multi_lingual/translations_helper'

describe ServiceCatalog::Translations::DownloadService, 'Service Catalog Download Translation' do

  include ::Catalog::ItemHelper
  include Translations::DownloadHelper
  include WorkspaceTestHelper
  include MultiLingual::TranslationsHelper
  include SharedFieldsHelper

  before { @agent.make_current }
  before_all do
    @account.make_current
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
    @workspace = create_workspace(state: Workspace::WORKSPACE_STATE[:active], primary: false)
    @workspace.language_mappings.destroy_all
    @workspace.translations.destroy_all
    @language_entity = create_language_mapping( { workspace_id: @workspace.display_id,
        lang_code: 'fr',
        module_type: 'service_catalog',
        updated_by: @agent.id
      })
  end

  before(:each) do
    reconcile_download_spec_workspace_and_account!
    I18n.locale = I18n.default_locale
    # Clear Thread-local Workspace.current so a stale non-primary WS from a prior example cannot mask
    # @primary_ws.make_current (downloads use Workspace.current in SharedFieldsDownloadBuilder).
    Workspace.reset_current
    # Avoid stale true from account cache/DB after the single-workspace example (pulls primary SHARED_FIELDS).
    allow(Workspace).to receive(:single_workspace_mode).and_return(false)
    @primary_ws = Workspace.primary_workspace
    @primary_ws.make_current
  end

  # Resets `single_workspace_mode` each example (leaks after the single-workspace example).
  # Reloads `@workspace` from DB so transactional rollback after workspace destruction does not leave
  # a stale destroyed ActiveRecord instance. Recreates the secondary workspace only when absent.
  def reconcile_download_spec_workspace_and_account!
    reset_download_spec_single_workspace_mode!
    refreshed = find_download_spec_secondary_workspace
    return @workspace = refreshed if refreshed

    recreate_download_spec_workspace!
  end

  def reset_download_spec_single_workspace_mode!
    @account.make_current
    settings_record = Account.current.account_additional_settings.reload
    settings_record.update!(additional_settings: settings_record.additional_settings.merge(single_workspace_mode: false))
    Account.current.clear_account_additional_settings_from_cache
    Account.current.reload
  end

  def find_download_spec_secondary_workspace
    wd = @workspace&.display_id
    # Never bind this spec's `@workspace` to the primary WS (primary carries fixture 11100 shared fields).
    Account.current.workspaces.find_by(primary: false, display_id: wd) if wd.present?
  end

  def recreate_download_spec_workspace!
    @workspace = create_workspace(state: Workspace::WORKSPACE_STATE[:active], primary: false)
    @workspace.language_mappings.destroy_all
    @workspace.translations.destroy_all
    @language_entity = create_language_mapping({ workspace_id: @workspace.display_id,
        lang_code: 'fr',
        module_type: 'service_catalog',
        updated_by: @agent.id
      })
  end

  context 'Master Download' do

    it 'Service Catalog Translation in non primary workspace' do
      @workspace.make_current
      category = create_service_category(nil, workspace_id: @workspace.display_id )
      item = create_service_item_with_all_custom_fields(category.id, { workspace_id: @workspace.display_id })
      object = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:master_download], language_entity: nil)
      response = object.safe_send(:generate_translation_content)
      expect(response[:SERVICE_CATEGORIES][category.name]).to_not(be_nil)
      expect(response[:SERVICE_ITEMS].keys.sort).to eq([item.display_id])
      item_hsh = response[:SERVICE_ITEMS][item.display_id]
      expect(valid_item_translation_structure?(item_hsh, item)).to be_truthy
    ensure
      @primary_ws.make_current
    end

    it 'download without shared fields when feature is disabled' do
      ws = Account.current.workspaces.find_by!(primary: false, display_id: @workspace.display_id).reload
      category = create_service_category(nil, workspace_id: ws.display_id )
      create_service_item(category.id, { workspace_id: ws.display_id })
      # Force the no reference form path for SharedFieldsDownloadBuilder (stable even when workspace
      # picks up seeded SR shared fields from blank-workspace fixtures).
      ws.make_current
      allow(ws).to receive(:service_catalog_reference_form).and_return(nil)
      file_meta = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:master_download], language_entity: nil).call
      expect(file_meta[1][:SHARED_FIELDS]).to_not be_present
      expect(file_meta[1][:SERVICE_ITEMS]).to be_present
    end

    it 'download with shared fields when feature is enabled and shared_field is present' do
      @workspace.make_current
      category = create_service_category(nil, workspace_id: Workspace.current.display_id )
      create_service_item(category.id, { workspace_id: Workspace.current.display_id })
      Workspace.current.service_catalog_reference_form.create_field type: 1001, **construct_create_field_params(field_type: :custom_text)
      file_meta = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:master_download], language_entity: nil ).call
      expect(file_meta[1][:SHARED_FIELDS]).to be_present
      expect(file_meta[1][:SERVICE_ITEMS]).to be_present
    end

    it 'download with shared fields key when feature is enabled and single workspace' do
      workspaces = Account.current.workspaces.all
      ids = workspaces.ids - [Workspace.primary_workspace.id]
      ids.each { |ws_id| Account.current.workspaces.find(ws_id).destroy }
      additional_settings = Account.current.account_additional_settings_from_cache.additional_settings.merge({single_workspace_mode: true})
      Account.current.account_additional_settings.update(additional_settings: additional_settings)
      allow(Workspace).to receive(:single_workspace_mode).and_return(true)
      Workspace.primary_workspace.make_current
      category = create_service_category(nil, workspace_id: Workspace.current.display_id )
      create_service_item(category.id, { workspace_id: Workspace.current.display_id })
      Workspace.current.build_service_catalog_reference_form(name: 'Service Catalog Reference Form', active: true) if Workspace.current.service_catalog_reference_form.blank?
      Workspace.current.service_catalog_reference_form.save
      reference_form = Workspace.current.service_catalog_reference_form
      reference_form.create_field type: 1009, label: Faker::Name.name, required: false
      file_meta = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:master_download], language_entity: nil ).call
      expect(file_meta[1][:SHARED_FIELDS]).to be_present
      expect(file_meta[1][:SHARED_FIELDS].size).to eq(reference_form.flat_visible_fields.size)
    end

    it 'download with shared fields data when feature is enabled' do
      @workspace.make_current
      category = create_service_category(nil, workspace_id: Workspace.current.display_id )
      create_service_item(category.id, { workspace_id: Workspace.current.display_id })
      Workspace.current.build_service_catalog_reference_form(name: 'Service Catalog Reference Form', active: true) if Workspace.current.service_catalog_reference_form.blank?
      Workspace.current.service_catalog_reference_form.save
      reference_form = Workspace.current.service_catalog_reference_form
      reference_form.create_field type: 1024, label: Faker::Name.name, required: false, field_options: { active: true, content_name: Faker::Name.name }
      custom_drop_down_params = construct_create_field_params(field_type: :custom_dropdown)
      reference_form.create_field custom_drop_down_params
      multi_drop_down_params = construct_create_field_params(field_type: :custom_multi_select_dropdown, workspace_id: @workspace.display_id, position: 1)
      reference_form.create_field multi_drop_down_params
      reference_form.create_field type: 1008, label: Faker::Name.name, required: false
      reference_form.create_field type: 1019, label: Faker::Name.name, required: false
      reference_form.create_field type: 1007, label: Faker::Name.name, required: false
      reference_form.create_field type: 1021, label: Faker::Name.name, required: false
      reference_form.create_field type: 1001, label: Faker::Name.name, required: false
      reference_form.create_field type: 1010, label: Faker::Name.name, required: false
      reference_form.create_field type: 1009, label: Faker::Name.name, required: false
      file_meta = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:master_download], language_entity: nil ).call
      expect(file_meta[1][:SHARED_FIELDS]).to be_present
      expect(file_meta[1][:SHARED_FIELDS].size).to eq(reference_form.flat_visible_fields.size)
      @workspace.service_catalog_reference_form.delete
    end
  end

  context 'Language Specific Download' do
    it 'Service Catalog translation' do
      @workspace.make_current
      category = create_service_category(nil, workspace_id: @workspace.display_id )
      item = create_service_item_with_all_custom_fields(category.id, { workspace_id: @workspace.display_id })
      category_hash = create_service_category_translation(@language_entity, @workspace)
      object = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:download_translations_by_language], language_entity: @language_entity)
      item_template_hash = object.safe_send(:item_hash_without_translation, item)
      create_catalog_item_translation(@language_entity, item, item_template_hash)
      response = object.safe_send(:generate_translation_content)
      expect(response[:SERVICE_CATEGORIES]).to eq(category_hash.translated_values)
    ensure
      @primary_ws.make_current
    end

    it 'download with shared fields when feature is enabled' do
      @workspace.make_current
      category = create_service_category(nil, workspace_id: Workspace.current.display_id )
      create_service_item_with_all_custom_fields(category.id, { workspace_id: @workspace.display_id })
      # Other examples may delete the workspace reference form; rebuild so master download always has shared fields.
      if Workspace.current.service_catalog_reference_form.blank?
        Workspace.current.build_service_catalog_reference_form(name: 'Service Catalog Reference Form', active: true)
        Workspace.current.service_catalog_reference_form.save
      end
      reference_form = Workspace.current.service_catalog_reference_form
      reference_form.create_field(type: 1001, **construct_create_field_params(field_type: :custom_text)) if reference_form.flat_visible_fields.blank?
      file_meta = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:master_download], language_entity: nil).call
      expect(file_meta[1][:SHARED_FIELDS]).to be_present
      expect(file_meta[1][:SERVICE_ITEMS]).to be_present
    end

    it 'download without shared fields when feature is enabled and shared_fields are empty' do
      @workspace.make_current
      category = create_service_category(nil, workspace_id: Workspace.current.display_id )
      create_service_item_with_all_custom_fields(category.id, { workspace_id: @workspace.display_id })
      allow(@workspace).to receive(:service_catalog_reference_form).and_return(nil)
      file_meta = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:master_download], language_entity: nil).call
      expect(file_meta[1][:SHARED_FIELDS]).to_not be_present
      expect(file_meta[1][:SERVICE_ITEMS]).to be_present
    end

    it 'download with shared fields data when feature is enabled' do
      @workspace.make_current
      category = create_service_category(nil, workspace_id: Workspace.current.display_id )
      create_service_item_with_all_custom_fields(category.id, { workspace_id: @workspace.display_id })
      if Workspace.current.service_catalog_reference_form.blank?
        Workspace.current.build_service_catalog_reference_form(name: 'Service Catalog Reference Form', active: true)
        Workspace.current.service_catalog_reference_form.save
      end
      reference_form = Workspace.current.service_catalog_reference_form
      reference_form.create_field type: 1024, label: Faker::Name.name, required: false, field_options: { active: true, content_name: Faker::Name.name }
      custom_drop_down_params = construct_create_field_params(field_type: :custom_dropdown)
      reference_form.create_field custom_drop_down_params
      multi_drop_down_params = construct_create_field_params(field_type: :custom_multi_select_dropdown, workspace_id: @workspace.display_id, position: 1)
      reference_form.create_field multi_drop_down_params
      reference_form.create_field type: 1008, label: Faker::Name.name, required: false
      reference_form.create_field type: 1019, label: Faker::Name.name, required: false
      reference_form.create_field type: 1007, label: Faker::Name.name, required: false
      reference_form.create_field type: 1021, label: Faker::Name.name, required: false
      reference_form.create_field type: 1001, label: Faker::Name.name, required: false
      reference_form.create_field type: 1010, label: Faker::Name.name, required: false
      reference_form.create_field type: 1009, label: Faker::Name.name, required: false
      file_meta = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:master_download], language_entity: nil).call
      expect(file_meta[1][:SHARED_FIELDS]).to be_present
      expect(file_meta[1][:SHARED_FIELDS].size).to eq(reference_form.flat_visible_fields.size)
      @workspace.service_catalog_reference_form.delete
    end

    it 'download with shared fields includes newly added shared fields along with existing translations' do
      @workspace.make_current
      allow(MultiLingual::TranslationService).to receive(:should_translate?).and_return(true)
      category = create_service_category(nil, workspace_id: Workspace.current.display_id )
      item = create_service_item(category.id, { workspace_id: @workspace.display_id })
      if Workspace.current.service_catalog_reference_form.blank?
        Workspace.current.build_service_catalog_reference_form(name: 'Service Catalog Reference Form', active: true)
        Workspace.current.service_catalog_reference_form.save
      end
      reference_form = Workspace.current.service_catalog_reference_form

      # Create initial shared fields
      existing_field1 = reference_form.create_field type: 1001, label: 'Existing Field 1', required: false
      existing_field2 = reference_form.create_field type: 1008, label: 'Existing Field 2', required: false
      reference_form.fields.each { |field| link_shared_field(reference_form, item, field) }

      # Upload translations for existing fields
      file_meta = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:master_download], language_entity: @language_entity).call
      expect(file_meta[1][:SHARED_FIELDS]).to be_present
      expect(file_meta[1][:SHARED_FIELDS].keys).to include(existing_field1.multilingual_display_name)
      expect(file_meta[1][:SHARED_FIELDS].keys).to include(existing_field2.multilingual_display_name)

      # Add translations to the fields
      translation_field_types = [:label, :placeholder, :choices, :translated_content]
      file_meta[1][:SHARED_FIELDS].each do |_fld_display_name, fld_hsh|
        translation_field_types.each do |field_key|
          if field_key == :translated_content && fld_hsh[:content].present?
            fld_hsh[field_key] = "#{fld_hsh[:content]} TRANSLATED"
          elsif fld_hsh[field_key].is_a?(Hash)
            fld_hsh[field_key].each { |key, _val| fld_hsh[field_key][key] = "#{key} TRANSLATED" }
          end
        end
      end

      @base_dir = Dir.mktmpdir
      test_file_path = File.join(@base_dir, 'upload_translations.yml')
      File.open(test_file_path, 'wb') { |file| file.write(file_meta[1]) }
      file = File.new(test_file_path)
      attachment = @language_entity.attachments.build(content: file, description: Faker::Lorem.characters(number: 10), account_id: @account.id)
      attachment.save!
      upload_handler = ServiceCatalog::Translations::UploadService.new(parsed_yaml_data: file_meta[1].deep_stringify_keys, language_entity: @language_entity)
      upload_handler.call

      # Download translations by language - should have the 2 existing fields with translations (and any other existing fields)
      file_meta = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:download_translations_by_language], language_entity: @language_entity).call
      expect(file_meta[1][:SHARED_FIELDS]).to be_present
      expect(file_meta[1][:SHARED_FIELDS].keys).to include(existing_field1.multilingual_display_name)
      expect(file_meta[1][:SHARED_FIELDS].keys).to include(existing_field2.multilingual_display_name)

      # Add a new shared field
      new_field = nil
      Sidekiq::Testing.inline! do
        new_field = reference_form.create_field type: 1009, label: 'New Field', required: false
        link_shared_field(reference_form, item, new_field)
      end

      # Download translations by language again - should now include the new field along with existing translated fields
      file_meta = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:download_translations_by_language], language_entity: @language_entity).call
      expect(file_meta[1][:SHARED_FIELDS]).to be_present
      expect(file_meta[1][:SHARED_FIELDS].keys).to include(existing_field1.multilingual_display_name)
      expect(file_meta[1][:SHARED_FIELDS].keys).to include(existing_field2.multilingual_display_name)
      expect(file_meta[1][:SHARED_FIELDS].keys).to include(new_field.multilingual_display_name)

      # Verify existing fields still have their translations
      existing_field1_hash = file_meta[1][:SHARED_FIELDS][existing_field1.multilingual_display_name]
      existing_field2_hash = file_meta[1][:SHARED_FIELDS][existing_field2.multilingual_display_name]
      expect(existing_field1_hash[:label][existing_field1.label]).to eq("#{existing_field1.label} TRANSLATED")
      expect(existing_field2_hash[:label][existing_field2.label]).to eq("#{existing_field2.label} TRANSLATED")

      # Verify new field has empty translations (structure but no translated values)
      new_field_hash = file_meta[1][:SHARED_FIELDS][new_field.multilingual_display_name]
      expect(new_field_hash).to be_present
      expect(new_field_hash[:label]).to be_present
      expect(new_field_hash[:label][new_field.label]).to eq('')

      # Verify that new field IS included in outdated data download (keeps original shared fields even if no outdated translations)
      file_meta = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:download_outdated_data], language_entity: @language_entity).call
      expect(file_meta[1][:SHARED_FIELDS]).to be_present
      expect(file_meta[1][:SHARED_FIELDS].keys).to include(new_field.multilingual_display_name)
      expect(file_meta[1][:SHARED_FIELDS].keys).to include(existing_field1.multilingual_display_name)
      expect(file_meta[1][:SHARED_FIELDS].keys).to include(existing_field2.multilingual_display_name)

      FileUtils.rm_f(test_file_path)
    ensure
      @primary_ws.make_current
    end
  end

  context 'Download Outdated items' do
    it 'Service Catalog translation in non-primary workspace' do
      @workspace.make_current
      category = create_service_category(nil, workspace_id: @workspace.display_id )
      item = create_service_item_with_all_custom_fields(category.id, { workspace_id: @workspace.display_id })
      item_with_valid_translation = create_service_item(category.id, { workspace_id: @workspace.display_id })
      create_service_category_translation(@language_entity, @workspace)
      object = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:download_outdated_data], language_entity: @language_entity)
      item_template_hash = object.safe_send(:item_hash_without_translation, item)
      create_catalog_item_translation(@language_entity, item, item_template_hash)
      create_catalog_item_translation(@language_entity, item_with_valid_translation, object.safe_send(:item_hash_without_translation, item))
      outdate_item_translation(@language_entity, item)
      response = object.safe_send(:generate_translation_content)
      expect(valid_item_translation_structure?(response[:SERVICE_ITEMS][item.display_id], item)).to be_truthy
      expect(response[:SERVICE_ITEMS][item_with_valid_translation.display_id]).to be_nil
    ensure
      @primary_ws.make_current
    end

    it 'download without shared fields data and if shared fields are not outdated' do
      @workspace.make_current
      allow(MultiLingual::TranslationService).to receive(:should_translate?).and_return(true)
      category = create_service_category(nil, workspace_id: Workspace.current.display_id )
      item = create_service_item(category.id, { workspace_id: @workspace.display_id })
      if Workspace.current.service_catalog_reference_form.blank?
        Workspace.current.build_service_catalog_reference_form(name: 'Service Catalog Reference Form', active: true)
        Workspace.current.service_catalog_reference_form.save
      end
      reference_form = Workspace.current.service_catalog_reference_form
      reference_form.create_field type: 1008, label: Faker::Name.name, required: false
      reference_form.fields.each { |field| link_shared_field(reference_form, item, field) }
      file_meta = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:master_download], language_entity: @language_entity).call
      expect(file_meta[1][:SHARED_FIELDS]).to be_present
      expect(file_meta[1][:SHARED_FIELDS].size).to eq(reference_form.flat_visible_fields.size)
      translation_field_types = [:label, :placeholder, :choices, :translated_content]
      file_meta[1][:SHARED_FIELDS].each { |_fld_display_name, fld_hsh| translation_field_types.each { |field_key| (field_key == :translated_content && fld_hsh[:content].present?) ? fld_hsh[field_key] = "#{fld_hsh[:content]} TEST CUSTOM LANG" : fld_hsh[field_key].each { |key, _val| fld_hsh[field_key][key] = "#{key} TEST CUSTOM LANG" } } }
      @base_dir = Dir.mktmpdir
      test_file_path = File.join(@base_dir, 'upload_translations.yml')
      File.open(test_file_path, 'wb') { |file| file.write(file_meta[1]) }
      file = File.new(test_file_path)
      attachment = @language_entity.attachments.build(content: file, description: Faker::Lorem.characters(number: 10), account_id: @account.id)
      attachment.save!
      upload_handler = ServiceCatalog::Translations::UploadService.new(parsed_yaml_data: file_meta[1].deep_stringify_keys, language_entity: @language_entity)
      upload_handler.call
      expect(Workspace.current.translations.where(workspace_id: @workspace.display_id, entity_type: 'ServiceCatalog::ReferenceForm', language_mapping_id: @language_entity.id).first).to be_present
      file_meta = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:download_translations_by_language], language_entity: @language_entity).call
      expect(file_meta[1][:SHARED_FIELDS]).to be_present
      # Verify newly added field is included in download_translations_by_language
      new_field = reference_form.create_field type: 1009, label: Faker::Name.name, required: false
      link_shared_field(reference_form, item, new_field)
      file_meta = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:download_translations_by_language], language_entity: @language_entity).call
      expect(file_meta[1][:SHARED_FIELDS].keys).to include(new_field.multilingual_display_name)
      # Delete a field and verify it's not included in downloads
      field_to_delete = reference_form.fields.first
      field_to_delete_display_name = field_to_delete.multilingual_display_name
      Sidekiq::Testing.inline! do
        reference_form.update_field field_to_delete.id, { deleted: true }
      end
      file_meta = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:download_translations_by_language], language_entity: @language_entity).call
      expect(file_meta[1][:SHARED_FIELDS].keys).to_not include(field_to_delete_display_name)
      file_meta = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:download_outdated_data], language_entity: @language_entity).call
      # Outdated data should be present with all current fields (including newly added ones, excluding deleted ones)
      expect(file_meta[1][:SHARED_FIELDS]).to be_present
      expect(file_meta[1][:SHARED_FIELDS].keys).to include(new_field.multilingual_display_name)
      expect(file_meta[1][:SHARED_FIELDS].keys).to_not include(field_to_delete_display_name)
      FileUtils.rm_f(test_file_path)
    end

    it 'download with shared fields data and outdated data when feature is enabled' do
      @workspace.make_current
      allow(MultiLingual::TranslationService).to receive(:should_translate?).and_return(true)
      category = create_service_category(nil, workspace_id: Workspace.current.display_id )
      item = create_service_item(category.id, { workspace_id: @workspace.display_id })
      if Workspace.current.service_catalog_reference_form.blank?
        Workspace.current.build_service_catalog_reference_form(name: 'Service Catalog Reference Form', active: true)
        Workspace.current.service_catalog_reference_form.save
      end
      reference_form = Workspace.current.service_catalog_reference_form
      reference_form.create_field type: 1008, label: Faker::Name.name, required: false
      custom_drop_down_params = construct_create_field_params(field_type: :custom_dropdown)
      custom_drop_down_params[:type] = 1003
      reference_form.create_field custom_drop_down_params
      multi_drop_down_params = construct_create_field_params(field_type: :custom_multi_select_dropdown, workspace_id: @workspace.display_id, position: 1)
      multi_drop_down_params[:type] = 1019
      reference_form.create_field multi_drop_down_params
      reference_form.create_field type: 1007, **construct_create_field_params(field_type: :custom_date_time)
      reference_form.create_field type: 1021, **construct_create_field_params(field_type: :custom_big_number)
      reference_form.create_field type: 1001, **construct_create_field_params(field_type: :custom_text)
      reference_form.create_field type: 1010, **construct_create_field_params(field_type: :custom_decimal)
      reference_form.create_field type: 1009, **construct_create_field_params(field_type: :custom_url)
      content_field = reference_form.create_field type: 1024, **construct_create_field_params(field_type: :custom_static_rich_text)
      reference_form.fields.each { |field| link_shared_field(reference_form, item, field) }
      file_meta = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:master_download], language_entity: @language_entity).call
      expect(file_meta[1][:SHARED_FIELDS]).to be_present
      expect(file_meta[1][:SHARED_FIELDS].size).to eq(reference_form.flat_visible_fields.size)
      translation_field_types = [:label, :placeholder, :choices, :translated_content]
      file_meta[1][:SHARED_FIELDS].each { |_fld_display_name, fld_hsh| translation_field_types.each { |field_key| (field_key == :translated_content && fld_hsh[:content].present?) ? fld_hsh[field_key] = "#{fld_hsh[:content]} TEST CUSTOM LANG" : fld_hsh[field_key].each { |key, _val| fld_hsh[field_key][key] = "#{key} TEST CUSTOM LANG" } } }
      @base_dir = Dir.mktmpdir
      test_file_path = File.join(@base_dir, 'upload_translations.yml')
      File.open(test_file_path, 'wb') { |file| file.write(file_meta[1]) }
      file = File.new(test_file_path)
      attachment = @language_entity.attachments.build(content: file, description: Faker::Lorem.characters(number: 10), account_id: @account.id)
      attachment.save!
      upload_handler = ServiceCatalog::Translations::UploadService.new(parsed_yaml_data: file_meta[1].deep_stringify_keys, language_entity: @language_entity)
      upload_handler.call
      expect(Workspace.current.translations.where(workspace_id: @workspace.display_id, entity_type: 'ServiceCatalog::ReferenceForm', language_mapping_id: @language_entity.id).first).to be_present
      file_meta = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:download_translations_by_language], language_entity: @language_entity).call
      expect(file_meta[1][:SHARED_FIELDS]).to be_present
      Sidekiq::Testing.inline! do
        reference_form.fields.each do |field|
          reference_form.update_field field.id, { label: "#{field.label} Updated" }
        end
      end
      reference_form.update_field content_field.id, { label: "#{content_field.label} Updated", field_options: { content_name: Faker::Lorem.sentence(word_count: 8) }}
      new_field_after_outdated = reference_form.create_field type: 1021, **construct_create_field_params(field_type: :custom_big_number)
      link_shared_field(reference_form, item, new_field_after_outdated)
      file_meta = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:download_outdated_data], language_entity: @language_entity).call
      expect(file_meta[1][:SHARED_FIELDS]).to be_present
      # Verify that newly added field (after translations were outdated) IS included in outdated data (keeps original structure)
      expect(file_meta[1][:SHARED_FIELDS].keys).to include(new_field_after_outdated.multilingual_display_name)
      file_meta[1][:SHARED_FIELDS].each { |_fld_display_name, fld_hsh| translation_field_types.each { |field_key| (field_key == :translated_content && fld_hsh[:content].present?) ? fld_hsh[field_key] = "#{fld_hsh[:content]} TEST CUSTOM LANG2" : fld_hsh[field_key].each { |key, _val| fld_hsh[field_key][key] = "#{key} TEST CUSTOM LANG2" } } }
      test_file_path = File.join(@base_dir, 'upload_translations.yml')
      File.open(test_file_path, 'wb') { |file| file.write(file_meta[1]) }
      file = File.new(test_file_path)
      attachment = @language_entity.attachments.build(content: file, description: Faker::Lorem.characters(number: 10), account_id: @account.id)
      attachment.save!
      upload_handler = ServiceCatalog::Translations::UploadService.new(parsed_yaml_data: file_meta[1].deep_stringify_keys, language_entity: @language_entity)
      upload_handler.call
      expect(Workspace.current.translations.where(workspace_id: @workspace.display_id, entity_type: 'ServiceCatalog::ReferenceForm', language_mapping_id: @language_entity.id).first).to be_present
      I18n.locale = @language_entity.language.to_sym
      current_user.update(language: @language_entity.language)
      translation_context = item.get_translation(user_language: @language_entity.language)
      ::Catalog::SharedFieldsMultiLingual::SharedFieldsTranslations.new().shared_fields_translation_context(translation_context, @language_entity.language) unless translation_context.nil?
      translated_labels = []
      reference_form.fields.each do |field|
        field_hash = translation_context.translated_values['custom_fields'][field.multilingual_display_name]
        translated_labels << ((field.type == 1024) ? field_hash['translated_content'] : field_hash['label'][field.label])
      end
      translated_labels.flatten.each do |value|
        expect(value.end_with?('TEST CUSTOM LANG2')).to be(true) if value != ''
      end
      FileUtils.rm_f(test_file_path)
    end
  end
end
