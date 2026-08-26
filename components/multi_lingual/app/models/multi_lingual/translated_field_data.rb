# frozen_string_literal: true
module MultiLingual
  class TranslatedFieldData < ApplicationRecord
    self.table_name = 'translated_field_data'

    self.primary_key = :id

    belongs_to_account

    belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id, inverse_of: :translations

    belongs_to :entity, polymorphic: true

    belongs_to :language_mapping, class_name: 'MultiLingual::LanguageMapping'

    scope :translations_for_entity, -> (entity_type, language) { where(entity_type: entity_type, language: language) }

    scope :for_language, -> (language) { where(language: language) }

    # for category object having this check
    def entity_api_name
      entity ? entity.api_name : entity_type
    end
  end
end
