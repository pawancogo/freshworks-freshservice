# frozen_string_literal: true
class AttachmentsController < ApiApplicationController

  include DefaultLocaleConcern
  include Helpdesk::AttachmentDownload::Helper

  PERMITTED_ATTACHMENT_VARIABLES = %W(shared_attachable_id)
  HTTP_REGEXP = %r{\Ahttps?:\/\/}

  before_action :validate_params, only: [:create, :update]
  before_action :build_object, only: [:create]
  before_action :verify_authenticity_token, if: :csrf_check_reqd?
  before_action :check_draft_type, only: :destroy
  before_action :check_shareable_attachment?, only: :update
  before_action :check_privilege, only: [:show, :preview_attachment], unless: :private_api?
  before_action :check_download_permission, only: [:show, :preview_attachment]
  before_action :verify_session, only: [:create, :update, :destroy]

  def create
    if @item.save
      Rails.logger.info "Attaching file size of over 35 MB for account: #{@item.account_id}" if @item.content_file_size >= 35.megabyte
      @json_response = Helpdesk::AttachmentBlueprint.render(@item, view: :public_api)
      render "/json_response"
    else
      render_custom_errors(@item)
    end
  end

  def show
    style = params[:style] || "original"
    redir_url = get_redirect_url(style, @item, params)
    redirect_to redir_url
  end

  def preview_attachment
    options = { view: :private_api, root: :attachment }
    options[:meta] = attachment_meta_data(params[:id].to_i) if params['include'] == 'adjacent_attachments'
    render_view(Helpdesk::AttachmentBlueprint, @item, 200, options)
  end

  def check_download_permission
    access_denied unless can_download?(@item, params)
  end

  # In FE, the attachments from api's are saved in ember store. When the delete call for attachment is fired for backend from ember we will remove it from ember store
  # There is no mapping for shared attachment in ember store, so when we delete an shared attachement the original attachments is removed, for this instead of delete we have handled in put call.
  # once the mapping done in Ember store will remove this call.
  def update
    if @item.destroy
      head :no_content
    else
      render_custom_errors
    end
  end

  private

  def multipart_form?
    request.content_mime_type.ref.eql?(:multipart_form)
  end

  def validate_params
    render_request_error(:bad_request, 400) if params[:content] =~ HTTP_REGEXP
  end

  def valid_content_type?
    super || multipart_form?
  end

  def allowed_permit_action?
    action.eql?(:create)
  end

  def attachment_params
    return params[cname] unless multipart_form?
    attached = params[:attachment]
    {
      content: attached.tempfile,
      content_file_name: attached.original_filename,
      content_content_type: attached.content_type,
      content_file_size: attached.size.to_i
    }
  end

  # only create for attachment is allowed for below params
  def accessible_permit_keys
    [:content, :content_file_name, :content_content_type, :content_file_size, :content_updated_at]
  end

    def check_draft_type
      unless @item.standalone? || check_destroy_permission
        access_denied
      end
    end

    def build_object
      @item = scoper.standalone.build(attachment_params)
    end

    def scoper
      current_account.attachments
    end

    def check_destroy_permission
      @items = Array(@item)
      super
    end

    def csrf_check_reqd?
      return super if User.current
      return false if @item.standalone?
      access_denied if invalid_non_login_action?
    end

    def invalid_non_login_action?
      User.current.nil? && !allowed_permit_action?
    end

    # def validate_params
    #   params.permit(PERMITTED_ATTACHMENT_VARIABLES, *ApiConstants::DEFAULT_INDEX_FIELDS)
    # end

    # to delete the shared attachment created via canned response for ticket and notes
    def check_shareable_attachment?
      return unless params['shared_attachable_id'] && private_api?
      @item = Helpdesk::SharedAttachment.where(attachment_id: params[:id].to_i).find_by(shared_attachable_id: params['shared_attachable_id'].to_i)
      log_and_render_404(params['shared_attachable_id']) if @item.nil?
    end

    def verify_session
      return if allowed_in_portal?(:anonymous_tickets) || current_account.feedback_widget_enabled?
      access_denied
    end
end
