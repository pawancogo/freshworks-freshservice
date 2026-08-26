# encoding: utf-8
class Helpdesk::AttachmentsController < ApplicationController

  include HelpdeskControllerMethods
  include Helpdesk::AttachmentDownload::Util
  include Helpdesk::AttachmentDownload::Helper
  skip_before_action :check_privilege
  before_action :load_item, only: [:text_content, :show]
  before_action :check_download_permission, only: [:show, :text_content]
  before_action :check_destroy_permission, only: [:destroy]
  before_action :set_native_mobile, only: [:show]
  before_action :load_shared, only: [:unlink_shared]
  def show
    style = params[:style] || "original"
    redir_url = get_redirect_url(style, @item, params)
    respond_to do |format|
      
      format.html do
        redirect_to redir_url
      end

      format.xml  do
        render :xml => @attachment.to_xml
      end
      format.nmobile do
        render :json => { "url" => redir_url}.to_json
      end
      format.all do
        redirect_to redir_url
      end
    end
  end

  def text_content
    style = params[:style] || "original".freeze
    data = CloudAdapter::Storage.read(@attachment.content.path(style.to_sym), @attachment.content.bucket_name)
    render body: data
  end

  def scoper
    current_account.attachments
  end

  def load_item
    @attachment = @item = scoper.find(params[:id])

    @item || raise(ActiveRecord::RecordNotFound)
  end

  def unlink_shared
    if can_unlink?
      @item.destroy
      flash[:notice] = t(:'flash.tickets.notes.remove_attachment.success')
    else
      flash[:notice] = t(:'flash.general.access_denied')
      redirect_to send(Helpdesk::ACCESS_DENIED_ROUTE)
    end
  end

  protected

    def load_shared
      @item = Helpdesk::SharedAttachment.where(attachment_id: params[:id]).find_by(shared_attachable_id: params[:note_id])
    end

    def can_unlink?
      privilege?(:manage_tickets) and ['Helpdesk::Note'].include? @item.shared_attachable_type
    end

    def check_download_permission
      access_denied unless can_download? @attachment, params
    end
end
