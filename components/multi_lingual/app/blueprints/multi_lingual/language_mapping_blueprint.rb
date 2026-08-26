# frozen_string_literal: true
module MultiLingual
  class LanguageMappingBlueprint < ApplicationBlueprint
    view :basic do
      field(:language) { |obj, _options| language_name(obj.language) }
      field :module_type
      field(:module_mapping) { |obj, _options| module_mapping(obj.module_type) }
      field :updated_by, name: :user_id
      fields :account_id, :workspace_id
    end

    view :config_export do
      fields :language, :module_type, :status
      association :translations, blueprint: MultiLingual::TranslatedValueBlueprint, view: :config_export
    end

    view :basic_info do
      field :language, name: :code
      field(:language) { |obj, _options| language_name(obj.language) }
    end

    view :language_mapping do
      include_view :basic_info
      field :status
      field :updated_at, name: :last_uploaded_on
      association :user, blueprint: UserBlueprint, view: :basic, name: :last_uploaded_by
    end

    private

    def self.language_name(code)
      I18n.t("multi_lingual.languages.#{Language.by_code(code).name.downcase}")
    end

    def self.module_mapping(module_type)
      case module_type
      when 'service_catalog'
        'sr_multi_lingual'
      end
    end
  end
end
