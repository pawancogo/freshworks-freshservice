# frozen_string_literal: true
module MultiLingual
  class LanguageMapping < ApplicationRecord
    include ::UtilityConcerns::CentralService

    self.table_name = 'language_mappings'

    DEFAULT_TRANSLATED_FIELDS = [:name, :short_description, :description]

    include ::InstanceManagementConcerns::ApiNameGenerator
    include ::InstanceManagement::ConfigurationConcern

    ASSOCIATION_TYPE = 'MultiLingual::LanguageMapping'

    # Make Sure IM been taken care, when new module types been introduced.
    MODULE_TYPES_SUPPORTED = %w(service_catalog)

    self.primary_key = :id

    belongs_to_account

    populate_api_name api_name_generator: ->(instance) { instance.safe_send(:format_api_name) }

    belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id, inverse_of: :language_mappings

    belongs_to :user, foreign_key: :updated_by, inverse_of: :language_mappings

    has_many :translations, class_name: 'MultiLingual::TranslatedFieldData', dependent: :delete_all

    has_one :translated_catalog_categories, -> { where(entity_type: 'Catalog::Category') }, class_name: 'MultiLingual::TranslatedFieldData', dependent: :destroy

    validates :module_type, inclusion: { in: MODULE_TYPES_SUPPORTED, message: '%{value} is not a valid module type' }

    has_many_attachments

    central_publishable central_target: :language_mapping, blueprint: LanguageMappingBlueprint, on: [:create, :update, :destroy]

    def configuration_label
      lang_obj = Language.by_code(language)
      # I18n.t('multi_lingual.configuration_label', language_name: I18n.t("multi_lingual.languages.#{lang_obj.name.downcase}").titleize, language_code: lang_obj.code )
      "#{lang_obj.name} (#{lang_obj.code}) - Translation Uploaded"
    end

    # This been referred in IM. When new modules introduced necessary handling should be made
    def config_module_type
      "#{module_type.to_s.camelize}MultiLingualConfiguration".to_sym
    end

    def import_translations_from_im(translation_hsh, object)
      translation_object = load_translation_object(translation_hsh[:entity_type], object.id)
      translation_object.assign_attributes(translation_hsh)
      translation_object.language_mapping_id = id
      translation_object.save
    end

    def load_translation_object(entity_type, entity_id)
      translation_obj = translations.find_by(entity_type: entity_type, entity_id: entity_id, workspace_id: workspace_id)
      translation_obj ||= translations.new(entity_type: entity_type, entity_id: entity_id, workspace_id: workspace_id)
      translation_obj
    end

    def populate_configuration?
      [MultiLingual::CommonConstants::UPLOAD_FILE_STATUS[:outdated], MultiLingual::CommonConstants::UPLOAD_FILE_STATUS[:uploaded]].include?(status)
    end

    def remove_configuration?
      [MultiLingual::CommonConstants::UPLOAD_FILE_STATUS[:processing], MultiLingual::CommonConstants::UPLOAD_FILE_STATUS[:failed]].include?(status)
    end

    def self.destroy_translations(removed_languages)
      Account.current.language_mappings.where(language: removed_languages).each do |lang_entity|
        lang_entity.destroy
      end
    end

    private

    def format_api_name
      [module_type, language].compact.join(API_NAME_MODULE_SEPARATOR)
    end
  end
end
