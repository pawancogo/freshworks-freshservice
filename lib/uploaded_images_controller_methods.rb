module UploadedImagesControllerMethods

  def self.included(base)
    base.send :before_action, :check_anonymous_user, only: [:create]
  end

  IMAGE_TYPES = ["image/jpeg", "image/png", "image/gif", "image/tiff", "image/bmp", "image/svg+xml"].deep_freeze

  def create
    response = image_build(get_image)
    respond_to do |format|
      format.html do
        render :json => response
      end
    end
  end

  def create_file
    splited_dataURI = splitBase64(params[:dataURI])
    render json: {error: t('error_parsing_given_file'), uniquekey: params['_uniquekey']} and return unless splited_dataURI

    data_f = StringIO.new(Base64.decode64(splited_dataURI[:data]))
    data_f.class_eval do
       attr_accessor :content_type, :original_filename, :tempfile
    end
    data_f.content_type = splited_dataURI[:type]
    data_f.original_filename = "blob#{params['_uniquekey']}.#{splited_dataURI[:extension]}"
    data_f.tempfile = data_f
    response = image_build(data_f)
    respond_to do |format|
      format.json do
        render :json => response
      end
    end
  end

  private

    def get_image
      params[:image][:uploaded_data]
    end

    def image_build(attached)
      attributes = {
        description: description_content,
        content_file_name: attached.original_filename,
        content_content_type: attached.content_type,
        content_file_size: attached.size.to_i,
        attachable_type: "#{cname} Upload"
      }
      @image = scoper.build(attributes)
      write_options = { content_type: @image.content_content_type }
      if attached.content_type.include?("image".freeze)
        write_options.merge!({acl: description_content})
      end
      if !(IMAGE_TYPES.include?(@image.content_content_type))
        error_message('error_inline_type')
      elsif (@image.image? && @image.save)
            path = s3_path(@image.id, @image.content_file_name)
            CloudAdapter::Storage.store(path,
                                       attached.tempfile, 
                                       s3_bucket, 
                                       write_options)
            return success_response
      else
        @image.errors.clear
        error_message('error_inline_size')
      end
      error_response
    end

    def s3_path(att_id, content_file_name)
      "data/helpdesk/attachments/#{Rails.env}/#{att_id}/original/#{content_file_name}"
    end

    def s3_bucket
      S3_CONFIG[:bucket]
    end

    def splitBase64(uri)
      if uri.match(%r{^data:(.*?);(.*?),(.*)$})
        return {
          type: $1, # "image/png"
          encoder: $2, # "base64"
          data: $3, # data string
          extension: $1.split('/')[1] # "png"
        }
      end
    end

    def success_response
      { filelink: @image.inline_url, fileid: @image.id, uniquekey: params["_uniquekey"], storetype: @image.store_type }
    end

    def error_response
      { error: @image.errors.blank? ? [] : @image.errors.full_messages.to_sentence, uniquekey: params["_uniquekey"] }
    end

    def scoper
      current_account.attachments
    end

    def description_content
      "private".freeze
    end 

    def error_message(error_message)
      @image.errors.add(I18n.t('error_title'), I18n.t("#{error_message}"))
    end

end