# frozen_string_literal: true

require 'spec_helper'

class DummyCloudFilesHelper
  include CloudFilesHelper
end

RSpec.describe CloudFilesHelper, type: :unit do

  let(:helper_instance) { DummyCloudFilesHelper.new }

  def uploaded_file_with_base_uri(uri)
    file = ActionDispatch::Http::UploadedFile.new(
      tempfile: Tempfile.new(['test', '.jpg']),
      filename: 'photo.jpg',
      type: 'image/jpeg'
    )
    file.instance_variable_set(:@base_uri, URI.parse(uri))
    file
  end

  def uploaded_file_without_base_uri
    ActionDispatch::Http::UploadedFile.new(
      tempfile: Tempfile.new(['test', '.jpg']),
      filename: 'photo.jpg',
      type: 'image/jpeg'
    )
  end

  it 'unescapes content_file_name from @base_uri when unescaping is enabled' do
    attachment_unescaping_enabled = double('AttachmentUnescapingEnabled', to_bool: true)
    attachments_assoc = double('AttachmentsAssociation')
    account = double('Account', id: 1, attachments: attachments_assoc, attachment_unescaping_enabled?: attachment_unescaping_enabled)
    allow(Account).to receive(:current).and_return(account)
    expect(account).to receive(:attachment_unescaping_enabled?).at_least(:once).and_return(attachment_unescaping_enabled)

    attachment = double(
      'Helpdesk::Attachment',
      id: 10,
      save: true
    )
    allow(attachment).to receive(:attachable_type=)
    allow(attachment).to receive(:skip_file_type_validation=)
    allow(attachment).to receive(:content_file_name=)
    allow(attachments_assoc).to receive(:build).and_return(attachment)

    file = uploaded_file_with_base_uri('file:///uploads/test%20file.jpg')
    helper_instance.build_custom_field_attachments([file])

    expect(attachment).to have_received(:content_file_name=).with('test file.jpg')
  end

  it 'does not modify content_file_name when unescaping is disabled' do
    attachment_unescaping_enabled = double('AttachmentUnescapingEnabled', to_bool: false)
    attachments_assoc = double('AttachmentsAssociation')
    account = double('Account', id: 1, attachments: attachments_assoc, attachment_unescaping_enabled?: attachment_unescaping_enabled)
    allow(Account).to receive(:current).and_return(account)

    attachment = double(
      'Helpdesk::Attachment',
      id: 11,
      save: true
    )
    allow(attachment).to receive(:attachable_type=)
    allow(attachment).to receive(:skip_file_type_validation=)
    expect(attachment).not_to receive(:content_file_name=)
    allow(attachments_assoc).to receive(:build).and_return(attachment)

    file = uploaded_file_with_base_uri('file:///uploads.jpg')
    helper_instance.build_custom_field_attachments([file])
  end

  it 'skips unescaping when uploaded file does not have @base_uri' do
    attachments_assoc = double('AttachmentsAssociation')
    account = double('Account', id: 1, attachments: attachments_assoc)
    allow(Account).to receive(:current).and_return(account)
    expect(account).not_to receive(:attachment_unescaping_enabled?)

    attachment = double(
      'Helpdesk::Attachment',
      id: 12,
      save: true
    )
    allow(attachment).to receive(:attachable_type=)
    allow(attachment).to receive(:skip_file_type_validation=)
    expect(attachment).not_to receive(:content_file_name=)
    allow(attachments_assoc).to receive(:build).and_return(attachment)

    file = uploaded_file_without_base_uri
    helper_instance.build_custom_field_attachments([file])
  end

  it 'does not set content_file_name when file has @base_uri but attachment_unescaping_enabled? is nil (lines 126-128)' do
    attachments_assoc = double('AttachmentsAssociation')
    account = double('Account', id: 1, attachments: attachments_assoc, attachment_unescaping_enabled?: nil)
    allow(Account).to receive(:current).and_return(account)

    attachment = double(
      'Helpdesk::Attachment',
      id: 13,
      save: true
    )
    allow(attachment).to receive(:attachable_type=)
    allow(attachment).to receive(:skip_file_type_validation=)
    expect(attachment).not_to receive(:content_file_name=)
    allow(attachments_assoc).to receive(:build).and_return(attachment)

    file = uploaded_file_with_base_uri('file:///uploads/test%20file.jpg')
    helper_instance.build_custom_field_attachments([file])
  end
end
