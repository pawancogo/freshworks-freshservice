# frozen_string_literal: true
module ServiceCatalog
  module Translations
    class DownloadService < ApplicationService
      include ServiceCatalog::TranslationConstants
      include ServiceCatalog::Translations::TranslationUtils

      def initialize(download_type:, language_entity:)
        @download_type = download_type
        @language_entity = language_entity
        @language_code = @language_entity&.language
      end

      def call
        generate_translation_content
        @files_meta
      end

      private

      attr_reader :download_type, :language_code, :language_entity

      def generate_translation_content
        initialize_file_meta
        add_category_hash_to_file
        download_scoper.find_in_batches(batch_size: 200) do |catalog_items|
          catalog_items.each do |catalog_item|
            add_item_to_file_string(catalog_item)
          end
        end
        add_shared_field_hash_to_file
        add_translation_to_file_string
      end

      def initialize_file_meta
        @file_no = 1
        @files_meta = {}
        @file_size = 0
        @translation_hsh = { SERVICE_CATEGORIES: {}, SERVICE_ITEMS:{} }
      end

      def add_category_hash_to_file
        if download_outdated_items? && language_entity&.translated_catalog_categories && !language_entity&.translated_catalog_categories.outdated
          @translation_hsh.delete(:SERVICE_CATEGORIES)
          return
        end
        @translation_hsh[:SERVICE_CATEGORIES] = unescape_hsh(service_category_hash)
      end

      def add_shared_field_hash_to_file
        shared_fields_builder = ::ServiceCatalog::Translations::SharedFieldsTranslations::SharedFieldsDownloadBuilder.new(
          download_type: download_type,
          language_code: language_code,
          language_entity: language_entity
        )
        @translation_hsh.merge!(shared_fields_builder.build)
      end

      def service_category_hash
        category_hash = Workspace.current.catalog_categories.each_with_object({}) { |category, hash| hash[category.name] = '' }
        return category_hash unless add_translations_for_category?
        enrich_category_translations(category_hash)
      end

      def add_translations_for_category?
        language_specific_downloads? && language_entity&.translated_catalog_categories.present?
      end

      def enrich_category_translations(category_hash)
        category_hash.merge(language_entity&.translated_catalog_categories.translated_values.slice(*category_hash.keys))
      end

      def download_scoper
        scoper = case download_type
        when DOWNLOAD_TYPE_ID_BY_KEY[:master_download] then
          Workspace.current.catalog_items.active
        when DOWNLOAD_TYPE_ID_BY_KEY[:download_translations_by_language] then
          Workspace.current.catalog_items.active.left_outer_joins(:translations).includes(:translations).where(translated_field_data: { language: language_code }).distinct
        when DOWNLOAD_TYPE_ID_BY_KEY[:download_outdated_data] then
          Workspace.current.catalog_items.active.left_outer_joins(:translations).includes(:translations).where('(translated_field_data.language = ? AND translated_field_data.outdated = true) OR translated_field_data.id IS NULL', language_code).distinct
        end
        scoper
      end

      def add_item_to_file_string(catalog_item)
        item_level_hsh = item_template_hash(catalog_item)
        item_yaml_size_in_mb = item_level_hsh.to_yaml.bytesize / (1024.0 * 1024.0)
        if exceeds_file_size?(item_yaml_size_in_mb)
          add_translation_to_file_string
          @file_no += 1
          @file_size = 0
          @translation_hsh = { SERVICE_ITEMS:{} }
        end
        @translation_hsh[:SERVICE_ITEMS][catalog_item.display_id] = item_level_hsh
        @file_size += item_yaml_size_in_mb
      end

      def add_translation_to_file_string
        @translation_hsh.delete_if { |_key, value| value.empty? }
        @files_meta[@file_no] = @translation_hsh
      end

      def item_template_hash(item)
        template_hsh = {}
        if download_by_language? && valid_translations_present?(item)
          template_hsh = existing_translation_item_hash(item)
        else
          template_hsh = item_hash_without_translation(item)
          if language_specific_downloads? && item_translations_present?(item)
            default_key_hash = template_hsh.slice(*DEFAULT_ITEM_FIELDS)
            template_hsh = enrich_item_translations(template_hsh, item.translations.select { |x| x.language.eql?(language_code) }.first.translated_values)
            template_hsh['translated_description'] = description_without_s3_url(template_hsh['translated_description'])
            template_hsh.merge!(default_key_hash)
          end
        end
        unescape_translation_hsh(template_hsh)
      end

      def master_download?
        download_type.eql?(DOWNLOAD_TYPE_ID_BY_KEY[:master_download])
      end

      def download_by_language?
        download_type.eql?(DOWNLOAD_TYPE_ID_BY_KEY[:download_translations_by_language])
      end

      def download_outdated_items?
        download_type.eql?(DOWNLOAD_TYPE_ID_BY_KEY[:download_outdated_data])
      end

      def language_specific_downloads?
        download_by_language? || download_outdated_items?
      end

      def item_translations_present?(item)
        item.translations.any? { |translation| translation.language.eql?(@language_code) }
      end

      def valid_translations_present?(item)
        item_translations_present?(item) && !item.translations.first.outdated
      end

      def existing_translation_item_hash(item)
        hsh = item.translations.select { |x| x.language.eql?(language_code) }.first.translated_values
        hsh['description'] = description_without_s3_url(item.description)
        hsh['translated_description'] = description_without_s3_url(hsh['translated_description'])
        ordered_hsh = hsh.slice(*REQUIRED_FIELDS_IN_YAML)
        ordered_hsh.merge!(hsh.except(*REQUIRED_FIELDS_IN_YAML))
        ordered_hsh
      end

      def unescape_translation_hsh(ordered_hsh)
        ordered_hsh.keys.each do |key|
          ordered_hsh[key] = unescape_string(ordered_hsh[key]) if DEFAULT_KEYS_TO_BE_UNESCAPED.include?(key)
        end
        return ordered_hsh unless ordered_hsh.key?(CUSTOM_FIELDS)
        ordered_hsh[CUSTOM_FIELDS].each do |_fld_display_name, fld_hsh|
          fld_hsh.keys.each do |key|
            fld_hsh[key] = unescape_hsh(fld_hsh[key]) if CUSTOM_FIELD_KEYS_TO_BE_UNESCAPED.include?(key)
          end
        end
        ordered_hsh
      end

      # Regex to get the attachment Id been used in the Description.
      # logic to remove S3 URL details and adding content file name to downloaded file.
      def description_without_s3_url(description)
        html_fragments = Nokogiri::HTML.fragment(description)
        html_fragments.css('img').each do |img_tag|
          img_tag['src'] = img_tag['src'].gsub(/\?token=[^&]+/, '?token=') if img_tag['src']
        end
        html_fragments.to_html
      end

      def item_hash_without_translation(item)
        item_hash = {}
        item_hash[:name] = item.name
        item_hash[:translated_name] = ''
        item_hash[:short_description] = item.short_description
        item_hash[:translated_short_description] = ''
        item_hash[:description] = <<-HTML
		  #{description_without_s3_url(item.description)}
    HTML
        item_hash[:translated_description] = ''
        custom_field_translation_hash = custom_field_template(item)
        item_hash[:custom_fields] = custom_field_translation_hash if custom_field_translation_hash.present?
        item_hash.deep_stringify_keys
      end

      def custom_field_template(item)
        fld_hash = {}
        item.flat_visible_fields.each do |fld|
          tmp_hsh = {}
          if fld.content_field?
            tmp_hsh = construct_content_field(fld)
          else
            tmp_hsh[:label] = { "#{fld.label}" => '' }
            tmp_hsh[:placeholder] = { "#{fld.placeholder}" => '' } if fld.placeholder.present?
            tmp_hsh[:choices] = field_choices_template(fld) if populate_fld_chocies?(fld)
          end
          fld_hash[fld.multilingual_display_name] = tmp_hsh
        end
        fld_hash
      end

      def enrich_item_translations(new_hsh, old_translation_hsh)
        new_hsh.each do |key, object|
          if object.is_a?(Hash) && old_translation_hsh[key].is_a?(Hash)
            enrich_item_translations(object, old_translation_hsh[key])
          else
            new_hsh[key] = old_translation_hsh[key] if old_translation_hsh.key?(key)
          end
        end
      end

      def exceeds_file_size?(item_yaml_size)
        (@file_size + item_yaml_size) > MAX_FILE_LIMIT
      end
    end
  end
end
