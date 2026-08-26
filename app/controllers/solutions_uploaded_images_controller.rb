class SolutionsUploadedImagesController < ApplicationController
  
  include UploadedImagesControllerMethods

  skip_before_action :check_privilege, only: [:index]

  def index
    @images = current_account.attachments.gallery_images
    respond_to do |format|
      format.html
      format.js
      format.json {
        render :json => @images.map { |i| { :thumb => i.expiring_url(:medium, 7.days),
                                            :image => i.inline_url,
                                            :title => i.content_file_name } }   
      }
    end
  end

  private
    
    def cname
      "Image"
    end
end