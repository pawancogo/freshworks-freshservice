# frozen_string_literal: true

require_relative '../../spec_helper'
require_relative '../../helpers/multi_lingual/translations_helper'

describe MultiLingual::DeleteTranslationsWorker, 'Delete Translations worker' do
  include MultiLingual::TranslationsHelper

  before_all do
    @account.make_current
    @workspace = Workspace.primary_workspace
    @workspace.make_current
    @agent.make_current
    @workspace.language_mappings.destroy_all
    @language_entity = create_language_mapping({
      workspace_id: @workspace.display_id,
      lang_code: 'ar',
      module_type: 'service_catalog',
      updated_by: @agent.id
    })
    @entity_ids = [1, 2, 3, 4, 5]
    @translated_field_data = FactoryBot.create_list(:translated_field_data, 5) do |record, index|
      record.workspace = @language_entity.workspace
      record.language = @language_entity.language
      record.entity_type = 'Catalog::Item'
      record.entity_id = @entity_ids[index]
      record.save! # Ensure the record is persisted
    end
  end

  it 'should delete all the translations of language when enqueued' do
    translations_count = @translated_field_data.size
    args = {
      workspace_id: @language_entity.workspace.display_id,
      download_type: 1,
      language: @language_entity.language,
      module_type: 'service_catalog'
    }
    expect do
      described_class.new.perform(args)
    end.to change { MultiLingual::TranslatedFieldData.where(entity_id: @entity_ids).count }.by(-translations_count)
  end

  it 'should not delete when module_type is invalid' do
    args = {
      workspace_id: @language_entity.workspace.display_id,
      download_type: 1,
      language: @language_entity.language,
      module_type: 'invalid'
    }
    expect do
      described_class.new.perform(args)
    end.to change { MultiLingual::TranslatedFieldData.where(entity_id: @entity_ids).count }.by(0)
  end

end
