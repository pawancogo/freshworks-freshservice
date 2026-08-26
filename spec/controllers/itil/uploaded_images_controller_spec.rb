require 'spec_helper'

describe Itil::UploadedImagesController do 
  setup :activate_authlogic

  context "create" do

    before(:each) do
      log_in(@agent)
    end

    it "success" do
      post :create, params: { :image => { :uploaded_data => Rack::Test::UploadedFile.new('spec/fixtures/files/image4kb.png','image/png')} }
      response.body.should include Account.current.itil_attachments.last.encoded_token
    end

    it "failure" do
      allow_any_instance_of(Itil::Attachment).to receive(:content_file_size).and_return(5242881)
      post :create, params: { :image => { :uploaded_data => Rack::Test::UploadedFile.new('spec/fixtures/files/image4kb.png','image/png')} }
      response.body.should =~ /#{I18n.t('error_inline_catalog_item')}/
    end

  end

end