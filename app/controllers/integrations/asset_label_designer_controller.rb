class Integrations::AssetLabelDesignerController < ApplicationController
  include UploadedImagesControllerMethods

  private
    def cname
      "Asset Label Designer"
    end
end