# frozen_string_literal: true
class Ticket::Channel::Freshdesk::ConversationsController < ::Ticket::ConversationsController
  include DefaultLocaleConcern
  include ::Freshdesk::IncidentHelperMethods
  include ::Freshdesk::IntegrationMethods
  include Freshdesk::Constants
  include ArchivalConcern

  skip_before_action :check_day_pass_usage_with_user_time_zone, :check_privilege, :can_send_user?
  before_action :load_parent_ticket, :set_render_options, only: [:create, :ticket_conversations]
  before_action :validate_conversation_request, :set_fd_notes_url, only: [:freshdesk_ticket_conversations]
  before_action :check_create_privilege, only: [:create]

  def freshdesk_ticket_conversations
    begin
      config = current_account.freshdesk_account.try(:configs).try(:dig, :inputs)
      response = request_client(@fd_notes_url, {}, jwt_header(config.dig(:fd_domain))).get
      if response.body && response.status.between?(200, 299)
        @response_data = ::Ticket::NoteBlueprint.render_as_hash(response.body, view: :ember_fd_ticket_note, root: :freshdesk_ticket_conversations)
        render '/response'
      else
        render_errors({message: 'error_in_fetching_fd_ticket_conversation'})
      end
    rescue Exception => e
      NewRelic::Agent.notice_error(e)
      Rails.logger.error("Error While getting freshdesk ticket conversation- #{e.message}")
      render_errors(nil)
    end
  end

  private

  def decorator_method
  end

  def load_parent_ticket
    @ticket = current_account.tickets.visible.find_by(display_id: params[:id]) || fetch_archived_entity(params[:id], true)
    log_and_render_404 unless @ticket
  end

  def load_archive_supported_actions
    [:ticket_conversations]
  end

  def set_render_options
    if create?
      status_code = 201
      root_name = :ticket_conversation
    else
      status_code = 200
      root_name = :ticket_conversations
    end
    @render_options = {
      render_blueprint:{
        blueprint_class: ::Ticket::NoteBlueprint,
        blueprint_options:{
          view: :freshdesk_ticket_note,
          select_fields: [],
          root: root_name
        },
        status: status_code
      }
    }
  end

  def validate_filter_params
    params.permit(*NOTE_FILTERABLE_FIELDS, *ApiConstants::DEFAULT_INDEX_FIELDS)
    @conv_filter_validator = Freshdesk::ConversationFilterValidation.new(params, nil, string_request_params?)
    render_errors(@conv_filter_validator.errors, @conv_filter_validator.error_options) unless @conv_filter_validator.valid?
  end

  def accessible_permit_keys
    "Ticket::ConversationConstants::#{action_name.upcase}_FIELDS".constantize
  end

  # rubocop:disable Metrics/AbcSize
  def load_conversations
    NOTE_FILTERABLE_FIELDS.each { |field| params[field] = params[field].to_bool if params[field].present? } if current_action?('ticket_conversations')
    conditions = (params.keys & NOTE_FILTERABLE_FIELDS).map!(&:to_sym)
    sources = Helpdesk::Note::SOURCE_KEYS_BY_TOKEN.reject { |src| src == 'meta' || src == 'feedback' }.values
    filter_condition = { deleted: false, source: sources } # default_filter
    conditions.each do |filter|
      filter_condition.merge!(params.slice(filter))
    end
    @loaded_conversations = @ticket.notes.visible.where(filter_condition).preload(*conversations_preload).order(order_clause(params))
  end

  def sanitize_params
    params[cname][:attachments] = params[cname][:attachments].map { |att| { resource: att } } if params[cname][:attachments].present?
    super
  end

  def build_attachments
    build_normal_attachments(@item, @attachments) if @attachments.present?
    super
  end

  def ticket_notes_count
    @loaded_conversations.length
  end
  # rubocop:enable Metrics/AbcSize

  def conversations_preload
    Freshdesk::Constants::NOTE_PRELOAD_ASSOC
  end

  def set_fd_notes_url
    config = current_account.freshdesk_account&.configs&.dig(:inputs)
    conv_visibility = config&.dig(:fd_conversation_visibility)
    request_params = { domain: config&.dig(:fd_domain), id: params[:id], per_page: params[:per_page], page: params[:page] }
    if conv_visibility != 'NONE' && conv_visibility == 'REPLIES_AND_PUBLIC_NOTES'.freeze
      request_params[:private_replies] = false
      @fd_notes_url = FD_PUBLIC_NOTES_URL % request_params
    else
      @fd_notes_url = FD_NOTES_URL % request_params
    end
  end

  # When Redis CHANNEL_API_JWT_ENFORCED is on, use base flow (force JWT with force_jwt_auth_except_actions).
  # When Redis is off (legacy), force JWT (true) but respect force_jwt_auth_except_actions for this controller.
  def force_jwt_auth?
    return super if channel_api_jwt_enforced?

    !force_jwt_auth_excepted_action?
  end

  def force_jwt_auth_except_actions
    Freshdesk::Constants::USER_SESSION_ACTIONS
  end

  def validate_conversation_request
    render_errors({ message: 'error_in_fetching_fd_ticket_conversation' }, { code: 'operation_not_allowed' }) and return unless current_account.freshdesk_linked?

    fd_ticket_id = params[:id] # for freshdesk_conversations endpoint alone, id is of FD ticket
    integrated_resource = current_account.freshdesk_account.integrated_resources.find_by(remote_integratable_id: fd_ticket_id)
    head :not_found and return unless integrated_resource

    fs_ticket = current_account.tickets.visible.find_by(id: integrated_resource.local_integratable_id)
    head :not_found and return unless fs_ticket

    head(:forbidden) and return unless current_user.has_ticket_permission?(fs_ticket)
  end
end
