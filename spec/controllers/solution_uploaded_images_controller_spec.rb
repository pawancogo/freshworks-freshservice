require 'spec_helper'

SAMPLE_FILES_SOLUTIONS_TEST = ["/files/ff-notification-icon-2x.png",
  "/files/favicon.ico",
  "/files/facebook.png"
]

describe SolutionsUploadedImagesController do
  include AttachmentHelper

  setup :activate_authlogic

  before(:each) do
    login_admin
    stub_attachment_virus_check
  end

  it_should_behave_like :UploadImages

  it "should list all the images created in index action" do
    @account.attachments.each &:destroy
    attachment_names = []
    SAMPLE_FILES_SOLUTIONS_TEST.each do |file_path|
      file_path = "#{Rails.root}/spec/fixtures#{file_path}"
      file = File.new(file_path)
      attachment = @account.attachments.build({
        :content => file,
      })
      attachment.description = "public"
      attachment.attachable_type = "Image Upload"
      attachment.save
      attachment_names << File.basename(file_path)
    end

    get :index, :format => 'json'
    response.status.should eql(200)

    response_array = JSON.parse(response.body)
    response_array.each do |attachment| 
      attachment.should have_key 'image'
      attachment.should have_key 'thumb'
      attachment.should have_key 'title'
    end

    titles = response_array.map{ |attachment| attachment['title'] }
    attachment_names.each do |name|
      titles.should include name
    end
  end



end