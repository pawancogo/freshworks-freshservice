# frozen_string_literal: true
class Attachments::ItilAttachmentsController < AttachmentsController
  include Helpdesk::AttachmentDownload::Helper
  include Journeys::JourneyPermission

  skip_before_action :check_draft_type, only: :destroy

  JOURNEY = 'Journey'.freeze
  TASK = 'Itil::ItTask'.freeze

  def create
    if @item.save
      Rails.logger.info "Attaching file size of over 35 MB for account: #{@item.account_id}" if @item.content_file_size >= 35.megabyte
      @json_response = Helpdesk::AttachmentBlueprint.render(@item, view: :private_api)
      render "/json_response"
    else
      render_custom_errors(@item)
    end
  end

  def destroy
    # For journey permission checks
    unless @item.standalone?
      case @item.attachable_type
      when JOURNEY
        return render_request_error(:unauthorized, 403) unless journey_request_edit_permission?(@item.attachable_id)
      when TASK
        it_task = Account.current.itil_tasks.find_by(id: @item.attachable_id)
        return render_request_error(:unauthorized, 403) unless journey_request_activity_edit_permission?(it_task)
      end
    end

    # default old behavior
    if @item.destroy
      head :no_content
    else
      render_custom_errors
    end
  end

  private

    def scoper
      current_account.itil_attachments
    end

end
