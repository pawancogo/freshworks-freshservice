class Itil::UploadedImagesController < Admin::AdminController

  include UploadedImagesControllerMethods

	skip_before_action :check_privilege

  private

  def scoper
    current_account.itil_attachments
  end

  # UploadedImagesControllerMethods - defines error_message with a param
  def error_message(str)
    @image.errors.add(I18n.t('error_title'), I18n.t('error_inline_catalog_item'))
  end

  def cname
	  "Catalog_Items Image"
  end

  def s3_bucket
    S3_CONFIG[:itil_bucket]
  end

  def s3_path(att_id, content_file_name)
    "#{att_id.to_s.reverse}/original/#{content_file_name}"
  end
  
end