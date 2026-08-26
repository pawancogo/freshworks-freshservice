# frozen_string_literal: true

class ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group
  STATIC_ACTIONS_HANDLER = {
    educate_user: ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::EducateUser,
    greeting_with_educate_user: ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::GreetUser,
    report_incident: ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::RaiseTicket
  }.with_indifferent_access
  STATIC_ACTIONS_HANDLER.default = ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::Default
  include ServiceBot::Message::Slack::AutoTicketCreationMethods

  def initialize(params:)
    @params = params
  end

  def call
    conv_summary_from_freddy if action.eql?('report_incident')
    STATIC_ACTIONS_HANDLER[action].new(params: @params).call if post_static_actions?
  end

  private

  def action
    @params[:responses][0][:intent_meta][:action]
  end

  # drop other events like 'message_received' to avoid spamming slack channels
  def post_static_actions?
    return true if Account.current.mee_slack_group_streaming? || va_auto_incident_creation_enabled?
    'app_mention'.eql?(@params[:channel_context][:event_type])
  end

  def conv_summary_from_freddy
    ServiceBot::Freddy::ConvSummary.new( params: @params ).call
  end
end
