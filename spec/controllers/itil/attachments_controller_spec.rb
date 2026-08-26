# frozen_string_literal: true
require 'spec_helper'

describe Itil::AttachmentsController do
  include AttachmentHelper
  include Itil::AttachmentHelper
  before(:each) do
    stub_attachment_virus_check
  end

  it "should set content type from whitelisted extensions" do
    file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
    attachment = @account.itil_attachments.build({
                                                   content: file
    })
    attachment.description = "public"
    attachment.attachable_type = "Image Upload"
    attachment.save
    attachment.reload.content_content_type.should be_eql("text/plain")
  end

  context 'utf-8 encoding for text files' do
    it 'should return the content_type as text/plain when flag is disabled' do
      file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
      attachment = @account.itil_attachments.build({
                                                     content: file
      })
      attachment.description = 'public'
      attachment.attachable_type = 'Image Upload'
      attachment.save
      attachment.reload.content_content_type.should be_eql('text/plain')
    end

    it 'should return the content_type as text/plain;charset=utf-8 for an attachment which has the content_type saved as text/plain in db and when flag is enabled' do
      file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
      attachment = @account.itil_attachments.build({
                                                     content: file
      })
      attachment.description = 'public'
      attachment.attachable_type = 'Image Upload'
      attachment.save
      allow_any_instance_of(Account).to receive(:utf8_encoding_for_text_files?).and_return(:true)
      attachment.reload.content_content_type.should be_eql(Helpdesk::Attachment::PLAIN_TEXT_WITH_UTF8_ENCODING)
    end

    it 'should set content type from whitelisted extensions' do
      allow_any_instance_of(Account).to receive(:utf8_encoding_for_text_files?).and_return(:true)
      file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
      attachment = @account.itil_attachments.build({
                                                     content: file
      })
      attachment.description = 'public'
      attachment.attachable_type = 'Image Upload'
      attachment.save
      attachment.reload.content_content_type.should be_eql(Helpdesk::Attachment::PLAIN_TEXT_WITH_UTF8_ENCODING)
    end
  end

  it 'should set binary content type for non whitelisted extensions' do
    file = fixture_file_upload('/custom_translation/translation.yml', 'text/yml', :binary)
    attachment = @account.itil_attachments.build({
                                                   content: file
    })
    attachment.description = 'public'
    attachment.attachable_type = 'Image Upload'
    attachment.save
    attachment.reload.content_content_type.should be_eql('application/octet-stream')
  end

  it 'should set on content type without spoofing' do
    file = fixture_file_upload('/custom_translation/translation.yml', 'text/yml', :binary)
    attachment = @account.itil_attachments.build({
                                                   content: file
    })
    attachment.description = 'public'
    attachment.attachable_type = 'Image Upload'
    attachment.content_content_type = 'application/octet-stream'
    attachment.save
    attachment.reload.content_content_type.should be_eql('application/octet-stream')
  end

  context 'Attachments Downloads when Attachable type is Journey' do
    before(:each) do
      setup
      build_itil_attachment('Journey')
    end
    let(:attachments) { Account.current.itil_attachments }
    let(:attachment_id) { attachments.first.id }

    it 'Attachments downloads when user is requster' do
      allow_any_instance_of(User).to receive(:customer?).and_return(true)
      get :show, params: { id: attachment_id }
      response.should be_redirect
      expect(response).to have_http_status(:found)
    end

    it 'Attachments downloads when user is requster' do
      allow_any_instance_of(Helpdesk::AttachmentDownload::Helper).to receive(:current_user).and_return(nil)
      get :show, params: { id: attachment_id }
      response.should be_redirect
      expect(response).to have_http_status(:found)
    end

    after(:each) do
      Account.current.itil_attachments.each(&:destroy)
    end
  end
end
