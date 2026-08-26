# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Slack::RaiseTicket::OpenTicketModal
  include ServiceBot::ExperienceHandler::Slack::ModalStateHelper
  include ServiceBot::EventHandlers::Concerns::ChatAiAgentChannelConcern
  include ServiceBot::WorkspaceHelper
  def initialize(params:)
    @params = params
    @account = Account.current
    @action_id = @params.dig(:action_id)
    @slack_workspace_id = params.dig(:client, :channel_unique_id)
    set_current_workspace
  end

  def call
    conv_summary_from_freddy
    send_freddy_feedback
    incident_view
  end

  private

  def send_freddy_feedback
    return if chat_ai_agent_deployed_in_account_level?
    ServiceBot::Freddy::Feedback.new(trace_id: button_action_value['trace_id'],
                                     property: :click_raise_ticket,
                                     params: freddy_feedback_payload).call
  end

  def incident_view
    case
    when servicebot_thread.present?
      thread_incident_view
    when complex_form?
      complex_view
    else
      simple_view
    end
  end

  def freddy_feedback_payload
    { is_helpful: button_action_value['is_helpful'], event_source: ServiceBot::EVENT_SOURCE[:slack], conversation_id: button_action_value['conversation_id'] }
  end

  def simple_view
    {
      "type": 'VIEW_UPDATE',
      "view": ServiceBot::ExperienceHandler::Slack::RaiseTicket::SimpleView.new(params: @params).call
    }
  end

  def complex_view
    {
    "type": 'VIEW_UPDATE',
    "view": ServiceBot::ExperienceHandler::Slack::RaiseTicket::ComplexView.new(params: @params).call
    }
  end

  def complex_form?
    @account.complex_incident_form?(channel: :slack, workspace_id: @slack_workspace_id)
  end

  def servicebot_thread
    @_servicebot_thread ||= ServicebotThread.find_by(thread_id: parent_message_ts || private_metadata['ts'])
  end

  def thread_incident_view
    {
      'type': 'VIEW_UPDATE',
      'view': SlackBlockKitBuilder.new(params: template_params, template: 'simple_message_modal').render
    }
  end

  def template_params
    {
      "message": I18n.t('answer_bot.templates.ticket_thread_exists', ticket_url: "<#{servicebot_thread.threadable.support_url}|#{servicebot_thread.threadable.human_display_id}>"), title: I18n.t('integrations.slack_template.create_ticket')
    }
  end

  def conv_summary_from_freddy
    return if chat_ai_agent_deployed_in_account_level?
    return unless %w[FS_SERVICE_BOT_RAISE_ADMISSIONS_TICKET_IN_GROUP FS_SERVICE_BOT_RAISE_ADMISSIONS_TICKET_IN_DM].include?(@action_id)
    ServiceBot::Freddy::ConvSummary.new( params: @params.merge(conversation_id: button_action_value['conversation_id']) ).call
  end
end
