require 'spec_helper.rb'

RSpec.describe TicketsUploadedImagesController do
  setup :activate_authlogic

  before(:each) do
    login_admin
  end

  it_should_behave_like :UploadImages
  
end