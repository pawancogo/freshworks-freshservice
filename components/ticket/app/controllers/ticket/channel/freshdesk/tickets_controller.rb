# frozen_string_literal: true
class Ticket::Channel::Freshdesk::TicketsController < Ticket::Channel::TicketsController
  skip_before_action :check_day_pass_usage_with_user_time_zone, :check_privilege, :handle_validation_errors
  skip_before_action :ticket_permission?, only: :destroy
  before_action :associate_fd_ticket, only: :create
  before_action :validate_fd_pre_req, only: :ticket_freshdesk
  before_action :set_render_options, only:[:create, :update, :show]
  before_action :can_access_ticket?, only: [:ticket_freshdesk]

  include DefaultLocaleConcern
  include ::Freshdesk::IncidentHelperMethods
  include ::Freshdesk::IntegrationMethods

  def requested_items
    options = {
      render_blueprint:{
        blueprint_class: ::Ticket::TicketBlueprint,
        blueprint_options:{
          view: :fd_integration_req_items,
          root: :requested_items
        },
        status: 200
      }
    }
    render_response(options)
  end

  def ticket_freshdesk
    begin
      fd_tkt_id = @item.fd_tkt_id
      config = current_account.freshdesk_account&.configs&.dig(:inputs)
      response = request_client(FD_TICKET_URL % {domain: config.dig(:fd_domain), id: fd_tkt_id}, {}, jwt_header(config.dig(:fd_domain))).get
      if response.body && response.status.between?(200, 299)
        if params[:ember_api]
          @response_data = ::Ticket::TicketBlueprint.render_as_hash(response.body, view: :ember_fd_ticket_info, root: :freshdesk_ticket,
                            id: params[:id], conv_visibility: config.dig(:fd_conversation_visibility))
        else
          Time.zone = User.current ? User.current.time_zone : (current_account.time_zone || Time.zone)
          @response_data = ::Ticket::TicketBlueprint.render_as_hash(response.body.with_indifferent_access, view: :fd_ticket_info, root: :freshdesk_ticket,
                            due_by: formated_date(Time.zone.parse(response.body['due_by'])))
        end
        render '/response'
      else
        render_errors({message: 'error_in_fetching_fd_ticket'})
      end
    rescue Exception => e
      NewRelic::Agent.notice_error(e)
      Rails.logger.error("Error While getting freshdesk ticket - #{e.message}")
      render_errors(nil)
    end
  end

  def skip_business_rule?
    true
  end

  def show
    render_show
  end

  private

  def validate_fd_pre_req
    return if current_account.freshdesk_linked? && @item.freshdesk_ticket.present?
    render_errors({message: 'error_in_fetching_fd_ticket'}, {code: 'operation_not_allowed'}) && return
  end

  def validate_params
    validator = Ticket::Freshdesk::TicketValidation.new(params[cname], @item, string_request_params?)
    @name_mapping = {}
    validator.valid?(action_name.to_sym) ? super : render_custom_errors(validator, true)
  end

  def sanitize_params
    params[cname][:source] = TicketConstants::SOURCE_KEYS_BY_TOKEN[:freshdesk] unless params[cname][:source].present?
    super
  end

  def validatable_ticket_fields
    @ticket_fields = Account.current.ticket_fields_from_cache
    @ticket_fields.each do |field|
      field.required = false
      field.required_for_closure = false
    end
  end

  def original_action_name
    action_name
  end

  def permitable_fields(custom_fields)
    ::Ticket::ApiTicketConstants::FD_FIELDS | ['custom_fields' => custom_fields]
  end

  def decorator_method
  end

  def scoper
    current_account.tickets.visible
  end

  def view_name
    :channel_fd_api
  end

  def set_render_options
    status_code = create? ? 201 : 200
    @render_options =  {
      render_blueprint:{
        blueprint_class: ::Ticket::TicketBlueprint,
        blueprint_options:{
          view: :fd_ticket_show,
          select_fields: [],
          root: :ticket
        },
        status: status_code
      }
    }
  end

  def verify_ticket_permission
    render_request_error :access_denied, 403 if @item.present? && @item.workspace_id.present? && current_account.archived_ws_ids_from_cache.include?(@item.workspace_id)
    true
  end

  def admin_module
    false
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

  def can_access_ticket?
    head(:forbidden) and return unless current_user.has_ticket_permission?(@item)
  end
end
