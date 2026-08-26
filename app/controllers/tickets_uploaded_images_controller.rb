class TicketsUploadedImagesController < ApplicationController

  include UploadedImagesControllerMethods

  skip_before_action :check_privilege

  private
    def cname
      "Tickets Image"
    end
end