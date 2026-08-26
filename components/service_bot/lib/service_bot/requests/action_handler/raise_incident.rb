# frozen_string_literal: true

class ServiceBot::Requests::ActionHandler::RaiseIncident
  include ServiceBot::Helpers::Ticket::ResponseHelper
  include ServiceBot::Helpers::TranslationsHelper
  include ServiceBot::WorkspaceHelper
  def initialize(params:)
    @params = params
    @account = Account.current
    @response = ServiceBot::Responses::TaskModuleResponse.new(task_action: :raise_incident)
    @task_type = params[:task_type] || 'message'
    set_current_workspace
  end

  def call
    response
  end

  private

  def response
    # TODO we can remove validation logic when MSTeams Support Adaptive Card 1.3 version which supports client side input validation
    if valid?
      construct_incident.execute
      ticket_card
    else
      validation_error_response
    end
  end

  def valid?
    construct_incident.valid?
  end

  def construct_incident
    @_construct_incident ||= ServiceBot::Services::RaiseIncident.new(
      payload: teams_payload,
      channel: :ms_teams,
      freddy_feedback: freddy_feedback
    )
  end

  def teams_payload
    @params[:teamsPayload]
  end

  def freddy_feedback
    { trace_id: teams_payload[:trace_id],
      is_helpful: teams_payload[:is_helpful],
      conversation_id: teams_payload[:conversation_id]}
  end

  def ticket_card
    @response.task_type = @task_type
    if success?
      construct_incident.user_can_access_ticket? ? detailed_ticket_response : restricted_ticket_response
      ask_feedback
    else
      @response.message = I18n.t('answer_bot.ticket_create_failed')
    end
    ServiceBot::TaskModuleBlueprint.render_as_json(@response, view: :card_response)
  end

  def detailed_ticket_response
    v2_account? ? v2_ticket_notifications : construct_v1_ticket_response
  end

  def restricted_ticket_response
    build_restricted_ticket_response(construct_incident.incident_ticket)
  end

  def success?
    construct_incident.errors.blank?
  end

  def validation_error_response
    ServiceBot::Requests::ActionHandler::RaiseIncidentInTeams.new(
      params: @params,
      errors: construct_incident.all_errors
    ).call
  end

  def ask_feedback
    return unless teams_payload[:ask_feedback]
    SidekiqWorker.enqueue(ServiceBot::PostAsyncMessageWorker, { action: :ask_feedback, params: @params })
  end

  def send_v2_ticket_created_notification
    params = { message: I18n.t("answer_bot.ticket_created"), ticket: construct_incident.incident_ticket, user_email: @params[:emailId], ext_conversation_id: teams_payload[:ext_conversation_id], ext_conversation_type: teams_payload[:ext_conversation_type] }
    ServiceBot::Msteams::Notifications::TicketUpdateNotification.new(params).call
  end

  def build_success_msg
    @response.task_type = 'continue'
    @response.task_action = :raise_incident_v2
    @response.message = I18n.t("answer_bot.templates.ticket_created")
    @response.template = :default_card
  end

  def construct_v1_ticket_response
    conversational_support_enabled? ? build_conversational_ticket_message(construct_incident.incident_ticket) : build_json_ticket_response(construct_incident.incident_ticket)
  end

  # Check if msteams account is installed with v2 version
  def v2_account?
    Account.current.msteams_v2_account?
  end

  def conversational_support_enabled?
    Account.current.conversational_support_in_slack_channel? && Account.current.va_summarize_enabled?
  end

  def v2_ticket_notifications
    conversational_support_enabled? ? post_conversational_ticket_creation_message_in_dm : send_v2_ticket_created_notification
    build_success_msg
  end

  def post_conversational_ticket_creation_message_in_dm
    ServiceBot::Actions::PostMessage.new(payload: conversational_ticket_message(construct_incident.incident_ticket)).call
  end

  def conversational_ticket_message(ticket)
    details = ticket_details(ticket)
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: { channel_type: 'ms_teams', user_email: @params.dig(:meta, :emailId), ext_conversation_id: teams_payload[:ext_conversation_id], ext_conversation_type: teams_payload[:ext_conversation_type] },
      template: :msteams_ticket_confirmation_thread,
      template_params: { status: details.dig(:status, :name), due_by: ticket.due_by, subject: details.dig(:subject), ticket_link: details.dig(:ticket_link), human_display_id: details.dig(:human_display_id) }
    ).teams_dm_payload
  end

  def ticket_details(ticket)
    @_ticket_details ||= ticket.as_blueprint(view: :service_bot_ticket_confirmation, options:  { notify_to: User.current }).deep_symbolize_keys!
  end
end
