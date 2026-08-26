# frozen_string_literal: true
FactoryBot.define do
  factory :language_mapping, class: MultiLingual::LanguageMapping do
    language { 'en' }
    status { MultiLingual::UploadConstants::UPLOAD_FILE_STATUS_BY_KEY[:processing] }
    module_type { MultiLingual::CommonConstants::SUPPORTED_MODULES.first }
    updated_by { 1 }
  end

  factory :translated_field_data, class: MultiLingual::TranslatedFieldData do
    workspace_id { Workspace.primary_workspace_display_id }
    language { 'en' }
    entity_type { 'Catalog::Item' }
    entity_id { SecureRandom.uuid }
  end

end
