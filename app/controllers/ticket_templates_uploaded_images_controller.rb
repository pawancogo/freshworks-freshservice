class TicketTemplatesUploadedImagesController < ApplicationController

  include UploadedImagesControllerMethods

  skip_before_action :check_privilege

  private
    def cname
      "Templates Image"
    end
end