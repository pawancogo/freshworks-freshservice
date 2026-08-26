# frozen_string_literal: true
class InlineImagesController < ApiApplicationController
  include UploadedImagesControllerMethods
  skip_before_action :check_privilege, :check_anonymous_user, :build_object, :validate_params, :sanitize_params, :before_build_object

  def create
    @response_data = image_build(get_image)
    render "/response", status: 201
  end

  private
  # params[:file] is from froala editor while params[:image][:uploaded_data] is from redactor.
  # We cannot change the parameters of froala to match that of redactor as froala expects only one level string param.
  def get_image
    params[:file]
  end

  #froala editor expects response to be sent in link param, whereas redactor expects filelink param
  def success_response
    { link: @image.inline_url, fileid: @image.id }
  end

  def valid_content_type?
    super || request.content_mime_type.ref.eql?(:multipart_form)
  end

end 