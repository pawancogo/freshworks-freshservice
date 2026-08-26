# frozen_string_literal: true

module ServiceCatalog
  module TranslationConstants
    DOWNLOAD_TYPES = [
      [1, :master_download, 'master_download'],
      [2, :download_translations_by_language, 'download_translations_by_language'],
      [3, :download_outdated_data, 'download_outdated_data'],
    ]

    DOWNLOAD_TYPE_KEY_BY_ID = Hash[ DOWNLOAD_TYPES.map { |m| [m[0], m[1]] } ]

    DOWNLOAD_TYPE_VALUE_BY_ID = Hash[ DOWNLOAD_TYPES.map { |m| [m[0], m[2]] } ]

    DOWNLOAD_TYPE_ID_BY_KEY = Hash[ DOWNLOAD_TYPES.map { |m| [m[1], m[0]] } ]

    MAX_FILE_LIMIT = 15

    REQUIRED_FIELDS_IN_YAML = %w(name translated_name short_description translated_short_description description translated_description)

    DEFAULT_ITEM_FIELDS = %w(name short_description description)

    CUSTOM_FIELDS = 'custom_fields'

    CHOICES = 'choices'

    CUSTOM_FIELD_PROPERTIES = [
      [:label, 'label'],
      [:placeholder, 'placeholder'],
      [:choices, 'choices'],
      [:content, 'content'],
      [:translated_content, 'translated_content']
    ]

    CUSTOM_FIELD_PROPERTIES_BY_KEYS = Hash[ CUSTOM_FIELD_PROPERTIES.map { |m| [m[0], m[1]] } ]

    CUSTOM_FIELD_PROPERTIES_BY_VALUES = Hash[ CUSTOM_FIELD_PROPERTIES.map { |m| [m[1], m[0]] } ]

    SERVICE_CATEGORIES = 'SERVICE_CATEGORIES'

    SERVICE_ITEMS = 'SERVICE_ITEMS'

    SHARED_FIELDS = 'SHARED_FIELDS'
    SHARED_FIELDS_ENTITY = 'ServiceCatalog::ReferenceForm'

    INVALID_DATA = 'invalid_data'

    REQUIRED_KEY = 'required_key'

    DEFAULT_KEYS_TO_BE_UNESCAPED = %w(name translated_name short_description translated_short_description)

    CUSTOM_FIELD_KEYS_TO_BE_UNESCAPED = %w(label placeholder choices)
  end
end
