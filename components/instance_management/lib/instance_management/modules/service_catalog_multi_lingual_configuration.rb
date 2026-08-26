# frozen_string_literal: true
module InstanceManagement
  module Modules
    class ServiceCatalogMultiLingualConfiguration < InstanceManagement::Modules::MultiLingualConfiguration
      def import(language_mapping, api_name, model_hash, import_options = {})
        validate_language(api_name)
        language_mapping ||= scoper.new( { api_name: api_name } )
        translated_data_hash = model_hash.delete(:translations)
        model_hash[:workspace_id] = Workspace.current.display_id
        previous_status = model_hash[:status]
        language_mapping.assign_attributes(model_hash)
        language_mapping.save
        import_translated_field_data(translated_data_hash, language_mapping)
        language_mapping.status = previous_status
        language_mapping.update_columns(status: previous_status)
        import_result(:completed, language_mapping)
      end

      private

      def validate_language(api_name)
        language = api_name.split('::').last
        raise InstanceManagement::Exceptions::ImportValidationException.new('Default languages differ between Source and Target Instance. Please ensure consistency before syncing.') if language.eql?(Account.current.main_portal.language)
        return if Account.current.supported_languages.include?(language)
        raise InstanceManagement::Exceptions::ImportValidationException.new('This language does not exist in the target instance. It needs to be added before sync.')
      end

      def import_translated_field_data(translated_data_hash, lang_entity)
        translated_data_hash.each do |translation_hsh|
          case translation_hsh[:entity_type]
          when 'Catalog::Category'
            translation_hsh.delete(:entity_api_name)
            lang_entity.import_translations_from_im(translation_hsh, lang_entity)
          when 'Catalog::Item'
            translation_hsh[:entity_id] = resolve(:CatalogItemConfiguration, translation_hsh.delete(:entity_api_name))
            next unless translation_hsh[:entity_id]
            item = load_catalog_item_object(translation_hsh[:entity_id])
            lang_entity.import_translations_from_im(translation_hsh, item)
          when 'ServiceCatalog::ReferenceForm'
            translation_hsh.delete(:entity_api_name)
            item = load_reference_form
            lang_entity.import_translations_from_im(translation_hsh, item)
          end
        end
      end

      def load_catalog_item_object(item_id)
        Workspace.current.catalog_items.find_by(id: item_id)
      end

      def load_reference_form
        Workspace.current.service_catalog_reference_form
      end

      def construct_hyperlink(model)
        "/ws/#{model.workspace_id}/a/admin/catalog-items/manage-translation"
      end

      def fallback_url(workspace_id)
        "/ws/#{workspace_id}/a/admin/catalog-items/manage-translation"
      end

      def module_type
        'service_catalog'
      end
    end
  end
end
