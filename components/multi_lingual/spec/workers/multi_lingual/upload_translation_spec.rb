# frozen_string_literal: true
require_relative '../../spec_helper'

describe MultiLingual::UploadTranslation, 'Upload Translation worker' do

  before { @agent.make_current }
  before_all do
    @account = Account.fetch_by_id(@account.id)
    @account.make_current
    @base_dir = Dir.mktmpdir
    @file_meta = ServiceCatalog::Translations::DownloadService.new(download_type: ServiceCatalog::TranslationConstants::DOWNLOAD_TYPE_ID_BY_KEY[:master_download], language_entity: nil).call
    @workspace = @account.workspaces.first
    @workspace.make_current
    @language_entity = @workspace.language_mappings.build(language: 'fr', module_type: 'service_catalog', updated_by: @agent.id)
    @language_entity.save
    @test_file_path = File.join(@base_dir, 'upload_translations.yml')
    File.open(@test_file_path, 'wb') { |file| file.write(@file_meta[1]) }
    file = File.new(@test_file_path)
    @attachment = @language_entity.attachments.build(content: file, description: Faker::Lorem.characters(number: 10), account_id: @account.id)
    @attachment.save!
  end

  it 'invalid file data should update status to failed' do
    allow(CloudAdapter::Storage).to receive(:read).and_return(@file_meta[1])
    options = { workspace_id: @workspace.display_id, lang_entity_id: @language_entity.id, attachments: [@attachment.id]}
    described_class.new.perform(options)
    @language_entity.reload
    expect(@language_entity.status).to eq(MultiLingual::CommonConstants::UPLOAD_FILE_STATUS[:failed])
  end

  it 'language status should move to updated when contents are parsed' do
    allow(CloudAdapter::Storage).to receive(:read).and_return(@file_meta[1].to_json)
    options = { workspace_id: @workspace.display_id, lang_entity_id: @language_entity.id, attachments: [@attachment.id]}
    described_class.new.perform(options)
    @language_entity.reload
    expect(@language_entity.status).to eq(MultiLingual::CommonConstants::UPLOAD_FILE_STATUS[:uploaded])
  end

  it 'should not fail when uploaded file have data in invalid format' do
    modified_file_data = @file_meta[1]
    item = @workspace.catalog_items.first
    modified_file_data[:SERVICE_ITEMS][item.display_id].delete('name')
    allow(CloudAdapter::Storage).to receive(:read).and_return(modified_file_data.to_json)
    options = { workspace_id: @workspace.display_id, lang_entity_id: @language_entity.id, attachments: [@attachment.id]}
    described_class.new.perform(options)
    @language_entity.reload
    expect(@language_entity.status).to eq(MultiLingual::CommonConstants::UPLOAD_FILE_STATUS[:uploaded])
  end
end
