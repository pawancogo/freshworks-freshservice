# frozen_string_literal: true
require_relative '../../spec_helper'

describe MultiLingual::LanguageMapping, 'Languge Mapping spec' do
  include MultiLingual::TranslationsHelper

  before_all do
    @workspace = Workspace.primary_workspace
    @workspace.make_current
    @workspace.language_mappings.destroy_all
    @workspace.translations.destroy_all
    @agent.make_current
    @language_entity = create_language_mapping( { workspace_id: @workspace.display_id,
        lang_code: 'tr',
        module_type: 'service_catalog',
        updated_by: @agent.id,
        status: 4
      })
    file_meta = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:master_download], language_entity: nil ).call
    ServiceCatalog::Translations::UploadService.new(parsed_yaml_data: file_meta[1].deep_stringify_keys, language_entity: @language_entity).call
  end

  it 'Should delete translations and language entities' do
    described_class.destroy_translations(['tr'])
    @account.reload
    expect(@account.translations.where(language: 'tr')).to eq([])
  end
end
