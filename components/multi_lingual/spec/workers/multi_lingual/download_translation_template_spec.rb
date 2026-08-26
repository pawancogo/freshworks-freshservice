# frozen_string_literal: true

require_relative '../../spec_helper'
require_relative '../../helpers/multi_lingual/translations_helper'

describe MultiLingual::DownloadTranslationTemplate, 'Download Translation template worker' do

  include MultiLingual::TranslationsHelper
  include ::Catalog::ItemHelper
  include WorkspaceTestHelper

  before { @agent.make_current }
  before_all do
    @account.make_current
    @workspace = create_workspace(state: Workspace::WORKSPACE_STATE[:active], primary: false)
    @workspace.make_current
    @workspace.language_mappings.destroy_all
    category = create_service_category(nil, workspace_id: @workspace.display_id )
    create_service_item_with_all_custom_fields(category.id, { workspace_id: @workspace.display_id })
    create_service_item(category.id, { workspace_id: @workspace.display_id })
    @language_entity = create_language_mapping( { workspace_id: @workspace.display_id,
        lang_code: 'fr',
        module_type: 'service_catalog',
        updated_by: @agent.id
      })
  end

  before do
    allow_any_instance_of(Helpdesk::Attachment).to receive(:doc_generator_attachment?).and_return(false)
  end

  it 'should master download' do
    args = { workspace_id: @workspace.display_id, download_type: 1, language: 'fr', module_type: :service_catalog}
    described_class.new.perform(args)
    attachment = @account.attachments.where(attachable_type: 'MultiLingual::MasterDownload').last
    file_content = CloudAdapter::Storage.read(attachment.content.path, attachment.content.bucket_name)
    parsed_content = YAML.safe_load(file_content)
    expect(parsed_content['SERVICE_CATEGORIES'].keys).to eq(@workspace.catalog_categories.map { |x| x.name })
  end

  it 'language specific download with valid language' do
    args = { workspace_id: @workspace.display_id, download_type: 2, language: 'fr', module_type: :service_catalog}
    described_class.new.perform(args)
    attachment = @account.attachments.where(attachable_type: 'MultiLingual::MasterDownload').last
    expect(attachment.present?).to eq(true)
  end

  it 'language specific download with invalid language code should throw expection' do
    args = { workspace_id: @workspace.display_id, download_type: 2, language: 'abc', module_type: :service_catalog}
    expect { described_class.new.perform(args) }.to raise_error(StandardError, 'Invalid Language')
  end

  it 'should download in zip format file limit exceeded' do
    allow_any_instance_of(ServiceCatalog::Translations::DownloadService).to(receive(:exceeds_file_size?).and_return(true))
    args = { workspace_id: @workspace.display_id, download_type: 1, language: 'fr', module_type: :service_catalog }
    described_class.new.perform(args)
    attachment = @account.attachments.where(attachable_type: 'MultiLingual::MasterDownload').last
    expect(attachment.content_file_name).to include('.zip')
  end
end
