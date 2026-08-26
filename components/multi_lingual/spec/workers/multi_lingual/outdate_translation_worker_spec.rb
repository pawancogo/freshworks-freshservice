# frozen_string_literal: true
require_relative '../../spec_helper'

describe MultiLingual::OutdateTranslationWorker, 'Outdate Translation worker' do

  include MultiLingual::TranslationsHelper
  include WorkspaceTestHelper
  include ::Catalog::ItemHelper

  before { @agent.make_current }
  before_all do
    @account.make_current
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
    @workspace = create_workspace(state: Workspace::WORKSPACE_STATE[:active], primary: false)
    @workspace.language_mappings.destroy_all
    @workspace.translations.destroy_all
    @workspace.make_current
  end

  before(:each) do
    @language_entity = create_language_mapping( { workspace_id: @workspace.display_id,
        lang_code: 'fr',
        module_type: 'service_catalog',
        updated_by: @agent.id
      })
  end

  it 'Creation of new catalog item should outdate translations' do
    category = create_service_category(nil, workspace_id: @workspace.display_id )
    Sidekiq::Testing.inline! do
      create_service_item(category.id, { workspace_id: @workspace.display_id } )
    end
    @language_entity.reload
    expect(@language_entity.status).to eq(3)
  end

  it 'Creation of new Category should outdate translations' do
    Sidekiq::Testing.inline! do
      create_service_category(nil, workspace_id: @workspace.display_id )
    end
    @language_entity.reload
    expect(@language_entity.status).to eq(3)
  end

  it 'Catalog item update should outdate translations' do
    category = create_service_category(nil, workspace_id: @workspace.display_id )
    item = create_service_item(category.id, { workspace_id: @workspace.display_id } )
    object = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:master_download], language_entity: nil)
    item_template_hash = object.safe_send(:item_hash_without_translation, item)
    create_catalog_item_translation(@language_entity, item, item_template_hash)
    Sidekiq::Testing.inline! do
      item.name = Faker::Lorem.word
      item.save!
    end
    @language_entity.reload
    expect(@language_entity.status).to eq(3)
    translated_values = item.translations.where(language: 'fr').first.translated_values
    expect(translated_values['translated_name']).to be_empty
  end

  it 'Category name update should outdate translations' do
    category = create_service_category(nil, workspace_id: @workspace.display_id )
    Sidekiq::Testing.inline! do
      category.name = Faker::Lorem.word
      category.save!
    end
    @language_entity.reload
    expect(@language_entity.status).to eq(3)
  end
end
