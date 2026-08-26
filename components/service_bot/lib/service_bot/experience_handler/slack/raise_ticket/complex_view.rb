# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Slack::RaiseTicket::ComplexView
  include ServiceBot::ExperienceHandler::Slack::ModalStateHelper
  include ServiceBot::ExperienceHandler::Slack::Conversation::Util
  include ServiceBot::ExperienceHandler::Slack::RaiseTicket::TemplateParamsHelper

  def initialize(params:)
    @params = params.with_indifferent_access
    @account = Account.current
  end

  def call
    SlackBlockKitBuilder.new(params: template_params, template: 'open_complex_ticket_form').render
  end

  private

  def template_params
    default_template_params.merge(
      portal_link: new_ticket_url,
      workspace_field: workspace_field
    )
  end

  def new_ticket_url
    Rails.application.routes.url_helpers.support_tickets_new_url(url_params)
  end

  def url_params
    (Account.current.support_v2? && workspace_id.present? && Workspace.current.try(:active?)) ? common_url_params.merge!({ workspace_id: workspace_id }) : common_url_params
  end

  def common_url_params
    {
      host: WorkspaceStrategies::Helpers::User.fetch('portal', nil, User.current).host,
      protocol: 'https',
      description: description,
      trace_id: preserved_context['trace_id'],
      is_helpful: preserved_context['is_helpful']
    }
  end

  def description
    return if payload_type.in?(['shortcut'])
    preserved_context['query_text'] || ticket_conversation || message_text
  end

  def ticket_conversation
    return unless slack_conversation
    conversation_and_link
  end

  def link_params
    {
      link_params: {
        external_group_id: slack_channel_id,
        channel_id: channel_id,
        ts: parent_message_ts
      }
    }
  end

  def conversation_and_link
    @conversation_and_link ||= conversation? ? "#{slack_conversation}#{channel_link}" : slack_conversation
  end

  def channel_link
    ServiceBot::Slack::ChannelLink.new(params: link_params).call.to_s.gsub(/\"/, "'")
  end

  def workspace_field
    @account.ticket_fields.find_by(field_type: 'default_workspace') if @account.multi_workspace_mode? && workspace_field_visible?
  end

  def workspace_field_visible?
    (User.current.agent? || @account.ticket_fields_from_cache.any? do |field|
      field.field_type == 'default_workspace' && field.visible_in_portal? && field.editable_in_portal?
    end) && (Workspace.fetch_accessible_workspace_ids.length >= 2)
  end

  def slack_conversation
    @_slack_conversation ||= ServiceBot::ExperienceHandler::Slack::Conversation.new(params: @params).call
  end

  def workspace_id
    state = @params.dig('action_block', 'payload', 'view', 'state', 'values')
    state['workspace_id'].values.first.dig('selectedOption', 'value') if state && state['workspace_id'].present?
  end
end
