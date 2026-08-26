# frozen_string_literal: true
module MultiLingual
  module TranslationsHelper
    def create_language_mapping(options)
      language_entity = MultiLingual::LanguageMapping.create(
        account_id: @account.id,
        workspace_id: options[:workspace_id],
        language: options[:lang_code],
        module_type: options[:module_type],
        status: options[:status] || 1,
        updated_by: options[:updated_by] || @account.users.first.id
        )
      language_entity.save!
      language_entity
    end

    def create_service_category_translation(language_entity, workspace)
      category_translated_obj = language_entity.build_translated_catalog_categories(workspace_id: workspace.display_id, language: language_entity.language, entity_id: language_entity.id)
      category_hash = Workspace.current.catalog_categories.each_with_object({}) { |category, hash| hash[category.name] = "#{Faker::Lorem.word}" }
      category_translated_obj.translated_values = category_hash
      category_translated_obj.save!
      category_translated_obj
    end

    def create_one_service_category_translation(category, language_entity, workspace)
      category_translated_obj = language_entity.build_translated_catalog_categories(workspace_id: workspace.display_id, language: language_entity.language, entity_id: language_entity.id)
      category_hash = {}
      category_hash[category.name] = "#{Faker::Lorem.word}"
      category_translated_obj.translated_values = category_hash
      category_translated_obj.save!
      category_translated_obj
    end

    def create_catalog_item_translation(language_entity, item, item_template_hsh)
      item_translation = item.translations.new(workspace_id: item.workspace_id, language: language_entity.language, language_mapping_id: language_entity.id)
      item_translation.translated_values = populate_data(item_template_hsh)
      item_translation.save!
      item_translation
    end

    def outdate_item_translation(language_entity, item)
      item_translation = item.translations.where(workspace_id: item.workspace_id, language: language_entity.language, language_mapping_id: language_entity.id).first
      item_translation.outdated = true
      item_translation.save!
    end

    def populate_data(hash)
      hash.each do |key, value|
        if value.is_a?(Hash)
          populate_data(value)
        elsif value.is_a?(String)
          hash[key] = "#{Faker::Lorem.word}"
        end
      end
    end

    def create_catalog_item_translation_with_template(language_entity, item)
      object = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:download_translations_by_language], language_entity: language_entity)
      item_template_hash = object.safe_send(:item_hash_without_translation, item)
      create_catalog_item_translation(language_entity, item, item_template_hash)
    end

    def setup_catalog_translations(language_entity, item, workspace)
      create_one_service_category_translation(item.category, language_entity, workspace)
      create_catalog_item_translation_with_template(language_entity, item)
    end
  end
end
