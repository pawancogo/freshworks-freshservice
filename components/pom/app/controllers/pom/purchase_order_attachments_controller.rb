# frozen_string_literal: true
class Pom::PurchaseOrderAttachmentsController < ApiApplicationController
  include EmberCloudFilesHelper

  HTTP_REGEXP = %r{\Ahttps?:\/\/}

  skip_before_action :load_object, only: [:attach]

  def create
    @item.save
    options = {view: :private_api, root: :purchase_order_attachments}
    render_view(::Helpdesk::AttachmentBlueprint, @item, 201, options)
  end

  def index
    render_attachment(scoper, 200)
  end

  def attach
    po = Pom::PurchaseOrder.find_by(display_id: params[:purchase_order_id])
    if params[:cloud_attachments]
      build_cloud_files_attachments(po, params[:cloud_attachments])
      po.save
    else
      Itil::Attachment.update(params[cname][:attachment_id],{attachable_type: "Pom::PurchaseOrder", attachable_id: po.id})
    end
    render_attachment(po, 200)
  end

  private

  def validate_params
    render_request_error(:bad_request, 400) if params[:content] =~ HTTP_REGEXP
  end

  def render_attachment(item, status)
    options = {view: :attachment, root: :purchase_order_attachments}
    render_view(Pom::PurchaseOrderBlueprint, item, status, options)
  end

  def scoper
    Pom::PurchaseOrder.find_by(display_id: params[:purchase_order_id])
  end

  def validate_filter_params(additional_fields = [])
    super('purchase_order_id')
  end

  def build_object
    @item = scoper.attachments.build(attachment_params)
  end

  def attachment_params
    params[cname].permit([:content,:content_file_name,:content_content_type,:content_file_size,:content_updated_at,:attachable_id,:attachable_type,:account_id])
  end

  def valid_content_type?
    super || request.content_mime_type.ref.eql?(:multipart_form)
  end

  def load_object
    super(scoper.attachments)
  end

  def validatable_workspace_id
    scoper.workspace_id
  end
end
