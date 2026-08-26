# frozen_string_literal: true

module Communication
  class BaseController < Communication::ApplicationController
    include Constants
    include ZoomConstants
    include RtsEventSender
    include Helpdesk::AttachmentDownload::Helper
    include Communication::CommunicationTranscriptExists

    skip_before_action :build_object, only: [:create, :preview, :attachment_transcripts]

    before_action :set_module_object
    before_action :load_object, only: [:show] # Moved it here so that for public API, we need to derive channel_type from the object

    before_action :set_channel_type, :validate_feature
    before_action :validate_module_object
    before_action :transform_payload, only: [:create], if: :public_api?
    before_action :set_sender_id, only: [:create, :preview]
    before_action :validate_filter_params, only: %i[index show]

    before_action :validate_params, only: [:create, :preview]
    before_action :load_objects, only: :index
    before_action :set_artifact_params, only: [:attachment_transcripts]
    before_action :communication_artifact_exists?, only: [:attachment_transcripts]
    before_action :ensure_zoom_channel, :validate_meeting_existence, only: [:destroy]

    attr_reader :channel_type, :module_object

    # call the channel_specific service to send communication.
    # the channel specific service can make use of communication_create_service to create communication object
    def create
      params[cname][:public_api] = public_api?
      response = channel_handler.new(params[cname]).call
      if response.success?
        render_data(response.item, status: response.status)
      else
        render_custom_errors(response.item, response.error_options_present)
      end
    end

    # preview endpoint is specific to email communication only.
    # we will validate the payload in foreground with the validate method and return the response on successful validation.
    # but the actual email processing will happen in bg with the call method after successful validation
    def preview
      response = Channels::Email::EmailPreviewService.new(params: params[cname]).validate
      if response.success?
        Channels::Email::EmailPreviewService.send_with_sidekiq(:call, { params: params[cname] } )
        render_data(response.item, status: :accepted)
      else
        render_custom_errors(response.item, response.error_options_present)
      end
    end

    def attachment_transcripts
      attachment_data = []
      @communication_artifacts.each do |communication_artifact|
        @shared_attachments = Helpdesk::SharedAttachment.where(
          shared_attachable_type: 'Communication::CommunicationArtifact',
          shared_attachable_id: communication_artifact.id
        )
        next if @shared_attachments.empty?
        @shared_attachments.each do |shared_attachment|
          helpdesk_attachment = Helpdesk::Attachment.where(id: shared_attachment.attachment_id).first
          next if helpdesk_attachment.nil?
          attachment_data << merge_attachment_data(helpdesk_attachment, communication_artifact)
        end
      end
      if attachment_data.empty?
        render_errors({ message: 'No valid attachments found', code: :not_found })
        return
      end
      render_view(Communication::CommunicationMessageBlueprint, attachment_data, 200, { view: :attachment_details, root: :attachments }  )
    end

    def merge_attachment_data(helpdesk_attachment, communication_artifact)
      style = params[:style] || 'original'
      helpdesk_attachment = helpdesk_attachment.attributes.symbolize_keys.merge({
                                                                                  canonical_path: Rails.application.routes.url_helpers.helpdesk_attachment_path(helpdesk_attachment),
                                                                                  recording_start_time: communication_artifact.recording_start_time,
                                                                                  recording_end_time: communication_artifact.recording_end_time,
                                                                                  canonical_url: Rails.application.routes.url_helpers.helpdesk_attachment_url(helpdesk_attachment, host: account.full_domain, protocol: account.main_url_protocol),
                                                                                  attachment_url: get_redirect_url(style, helpdesk_attachment, params),
                                                                                  artifact_type: communication_artifact.artifact_type })
      helpdesk_attachment
    end

    def show
      render_view(blueprinter, @item, :ok, blueprinter_options)
    end

    def index
      render_view(blueprinter, @items, :ok, blueprinter_options)
    end

    def destroy
      return head :no_content if meeting_deleted?
      return render_request_error :live_meeting_cannot_be_deleted, 422 if meeting_live?
      current_user_id = User.current.id
      updated_meta_info = @communication_channel.meta_info || {}
      updated_meta_info[META_INFO_STATUS_KEY] = ZOOM_MEETING_DELETED_STATUS

      if @communication_channel.update(
        is_deleted: true,
        deleted_at: Time.current,
        deleted_by: current_user_id,
        meta_info: updated_meta_info
      )
        send_meeting_deletion_event
        head :no_content
      else
        Rails.logger.error("Failed to delete communication channel #{params[:id]} by user #{current_user_id}")
        render_base_error(:cannot_delete, :internal_server_error)
      end
    end

    private

    def ensure_zoom_channel
      return if @channel_type == ZOOM_CHANNEL_TYPE
      render_request_error :unprocessable_entity, 422
    end

    def validate_meeting_existence
      @communication_channel = CommunicationChannel.find_by(communication_id: params[:id]) || log_and_render_404
    end

    def meeting_live?
      return false unless @communication_channel&.meta_info
      @communication_channel.meta_info[META_INFO_STATUS_KEY] == ZOOM_MEETING_STARTED_STATUS
    end

    def meeting_deleted?
      @communication_channel&.is_deleted == true
    end

    def scoper
      module_object.communications
    end

    def load_object
      @item = scoper.includes(:communication_channels).find_by(id: params[:id].to_i)
      log_and_render_404 unless @item
    end

    def load_objects
      if channel_type == ZOOM_CHANNEL_TYPE && !public_api?
        @items = scoper.includes(:communication_channels).where(conditions).joins(:communication_channels)
                       .order(Arel.sql("
                            CASE
                              WHEN JSON_EXTRACT(communication_channels.meta_info, '$.#{META_INFO_STATUS_KEY}') = '#{ZOOM_MEETING_STARTED_STATUS}' THEN 0
                              WHEN COALESCE(JSON_EXTRACT(communication_channels.meta_info, '$.#{TRANSCRIPT_COUNT_KEY_NAME}'), 0) > 0 THEN 2
                              WHEN JSON_EXTRACT(communication_channels.meta_info, '$.#{META_INFO_STATUS_KEY}') = '#{ZOOM_MEETING_ENDED_STATUS}' THEN 3
                              ELSE 1
                            END"), created_at: :desc)  # live meetings first, then non-ended meetings, then meetings with transcript, then ended meetings, all ordered by created_at desc within each group
                       .paginate(page: page, per_page: per_page)
      else
        @items = scoper.includes(:communication_channels).where(conditions).joins(:communication_channels).order(id: :desc).paginate(page: page, per_page: per_page)
      end
    end

    def conditions
      base_conditions = { communication_channels: { channel_type: channel_type } }
      base_conditions[:communication_channels][:is_deleted] = false if channel_type == ZOOM_CHANNEL_TYPE
      base_conditions
    end

    def determine_channel_type
      case action_name
      when 'show'
        # load_object will set @item, which has communication_channels
        # Set channel_type in params as it is required for params validation
        @item&.communication_channels&.first&.channel_type
      when 'index'
        return if params['type'].blank?
        params['channel_type'] = params.delete('type')
        params['channel_type']
      else
        params[cname]&.dig(:type)
      end
    end

    def set_channel_type_for_public_api
      @channel_type ||= determine_channel_type
      params['channel_type'] ||= @channel_type # This is set to avoid param validation errors
    end

    def set_channel_type
      if public_api?
        set_channel_type_for_public_api
        error_message = 'invalid type in request'
      else
        # for index we will get channel_type from the query params where as for post we will get it from payload.
        @channel_type ||= params['channel_type'] || params.dig('channels', 0, 'channel_type')
        error_message = 'invalid channel_type in request'
      end
      render_errors({ message: error_message }) unless CHANNEL_HANDLERS.key?(@channel_type)
    end

    def set_sender_id
      # for email channel, we will set the current user as the sender_id
      # We will ignore the sender_id coming in the params
      return unless @channel_type == EMAIL_CHANNEL_TYPE && current_user.present?

      params[cname][:sender_id] = User.current.id
      params[cname][:sender_email] = User.current.email
    end

    def blueprinter
      CommunicationMessageBlueprint
    end

    # TODO: Refractor this method after the private APIs are updated.
    # Ideally index should use communications and show should use communication
    def root_name
      (action_name == 'show' && public_api?) ? :communication : :communications
    end

    def blueprinter_options
      { root: root_name, view: select_blueprinter_view, meta: @items ? paginated_meta : nil, channel_type: channel_type }
    end

    def select_blueprinter_view
      view_map = public_api? ? BLUEPRINTER_PUBLIC_VIEW_MAP : BLUEPRINTER_VIEW_MAP
      view_map[channel_type.to_sym][action_name.to_sym]
    end

    def paginated_meta
      ListMetaBuilder.new(@items)
    end

    def validate_params
      # fetch will ensure empty params as well which we need for channels like zoom
      params[cname] = params.fetch(cname, {}).merge(channel_query_params).permit(CONTROLLER_CREATE_ATTRIBUTES)
    end

    def valid_content_type?
      return true if super
      # Allow multipart for public API when attachments are being uploaded
      allowed_content_types = public_api? ? [:json, :multipart_form] : [:json]
      allowed_content_types.include?(request.content_mime_type.ref)
    end

    # db attributes are object_id and object_type
    def channel_query_params
      { object_id: params['module_id'], object_type: params['module_type'], channel_type: channel_type }
    end

    def channel_handler
      @_channel_handler ||= Constants.const_get(CHANNEL_HANDLERS[channel_type][action.to_s])
    end

    def validate_filter_params
      params.permit(*ApiConstants::DEFAULT_INDEX_FIELDS, *CONTROLLER_INDEX_ATTRIBUTES)
      # we need path to have certain permitted query params such as channel_type
      @path_validator = CommunicationPathValidation.new(params)
      render_errors @path_validator.errors, @path_validator.error_options unless @path_validator.valid?
    end

    # module object and module_id will be fetched from route and is the resource for which we are creating the communication, ex: ticket, problem etc
    def set_module_object
      @module_object = current_account.send(params[:module_type]).find_by(display_id: params[:module_id])
      log_and_render_404 unless module_object
    end

    def validate_feature
      raise NotImplementedError
    end

    def transform_payload
      # noop - override in subclass if needed
    end

    def validate_module_object
      # noop - override in subclass if needed
    end

    def send_meeting_deletion_event
      ticket_id = @communication_channel.communication.object_id
      trace_id = "#{ZOOM_RTS_EVENT_TRACE_ID_PREFIX}#{ticket_id}_#{SecureRandom.hex(RANDOM_HEX_STRING_LENGTH)}"

      send_event_to_rts("#{COMM_RTS_CHANNEL_NAME}#{ticket_id}", trace_id, build_meeting_deleted_rts_message(ticket_id), ZOOM_RTS_EVENT_CONTEXT_TYPE)
    end

    def build_meeting_deleted_rts_message(ticket_id)
      metadata = {
        status: ZOOM_MEETING_DELETED_STATUS,
        actor_id: User.current.id
      }

      event_data = {
        event: ZOOM_RTS_EVENT_DELETE_TYPE,
        channel_type: ZOOM_CHANNEL_TYPE,
        module_type: TICKET_MODULE_TYPE,
        module_id: ticket_id.to_s,
        resource_type: MEETING_RESOURCE_TYPE,
        resource_id: @communication_channel.remote_integratable_id.to_s,
        metadata: metadata
      }

      event_data
    end

    def communication_artifact_exists?
      communication_transcript_exists?
    end

    def set_artifact_params
      params[cname] ||= {}
      params[cname][:module_id] = params[:module_id]
      params[cname][:communication_id] = params[:communication_id]
      params[cname][:type] = params[:type]
    end

    def self.wrap_params
      ['communication', { format: [:json, :multipart_form] }]
    end

    # Since wrap params arguments are dynamic & needed for checking if the resource allows multipart, placing this at last.
    wrap_parameters(*wrap_params)
  end
end
