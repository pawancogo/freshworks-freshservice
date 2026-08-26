# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Slack::RaiseTicket::SimpleView
  include ServiceBot::ExperienceHandler::Helper::IncidentSummaryStore
  include ServiceBot::ExperienceHandler::Slack::ModalStateHelper
  include ServiceBot::ExperienceHandler::Slack::Conversation::Util
  include ServiceBot::ExperienceHandler::Slack::RaiseTicket::TemplateParamsHelper

  def initialize(params:, external_template_params: {})
    @params = params
    @account = Account.current
    @action_id = @params.dig(:action_id)
    @user = User.current
    @external_template_params = external_template_params.merge(action_id: @action_id)
  end

  def call
    SlackBlockKitBuilder.new(params: template_params, template: 'open_ticket_modal').render
  end

  private

  def ticket_fields
    ServiceBot::IncidentFields.new(requester_scope: User.current.customer?, skipped_fields: skipped_fields, default_fields: default_fields, channel: :slack).call
  end

  def default_fields
    [:default_requester, :default_subject, :default_description]
  end

  def skipped_fields
    [].tap do |skipped_fields|
      skipped_fields << :default_department if WorkspaceStrategies::Helpers::ServiceBot.fetch('departments_empty?')
    end
  end

  def template_params
    default_template_params
      .merge(ticket_fields: fetch_ticket_fields)
      .merge(@external_template_params)
      .merge(prefilled_form_params)
  end

  def fetch_ticket_fields
    show_workspace_field? ? ticket_fields.insert(0, Account.current.ticket_fields.find_by(field_type: 'default_workspace')) : ticket_fields
  end

  def show_workspace_field?
    @account.multi_workspace_mode? && workspace_field_visible?
  end

  def workspace_field_visible?
    (User.current.agent? || @account.ticket_fields_from_cache.any? do |field|
      field.field_type == 'default_workspace' && field.visible_in_portal? && field.editable_in_portal?
    end) && (Workspace.fetch_accessible_workspace_ids.length >= 2)
  end

  def prefilled_form_params
    return { "conversation_summary" => message_action_query_text } if %w[create_ticket_servicebot FS_SERVICE_BOT_SHORTCUT_TICKET_WORKSPACE_FIELD_CHANGED_IN_DM FS_SERVICE_BOT_SHORTCUT_TICKET_WORKSPACE_FIELD_CHANGED_IN_GROUP].include?(@params[:action_id]) || !@account.va_summarize_enabled?
    wait_for_incident_form_fields do |success|
      if success
        messages_with_warnings
      else
        { ai_warning_message: I18n.t('integrations.service_bot.warnings.prefilled_forms_warning') }
      end
    end
  end

  def messages_with_warnings
    Account.current.mee_multi_modal_support? ? messages.merge(attachment_warning: I18n.t('answer_bot.templates.attachment_size_warning', channel: 'Slack')) : messages
  end

  protected

  def conversation_id
    preserved_context['conversation_id']
  end
end
