SAMPLE_FILES = ["#{Rails.root}/public/images/misc/ff-notification-icon-2x.png",
  "#{Rails.root}/public/images/logos/misc/favicon.ico",
  "#{Rails.root}/public/images/misc/facebook.png"
]

shared_examples_for :UploadImages do

  it "should upload an attachment in create action" do
    upload = fixture_file_upload(SAMPLE_FILES.first, "image/png")
    post :create, params: { :image => { :uploaded_data => upload } }
    response.status.should eql(200)
    file_name = @account.attachments.find(JSON.parse(response.body)['fileid']).content_file_name
    file_name.should eql(upload.original_filename)
  end

end
