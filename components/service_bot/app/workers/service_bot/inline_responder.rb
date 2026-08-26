# frozen_string_literal: true
class ServiceBot::InlineResponder < BaseWorker
  include ServiceBot::MessageHelper
  EVENT_TYPES = [MESSAGE_RECEIVED, TASK_MODULE, APP_CONNECTED]
  sidekiq_options queue: :freshchannel_message, retry: 1

  def perform(args = {})
    @params = args.deep_symbolize_keys
    set_current_user
    Account.current.msteams_v2_account? && Helpdesk::Utils::LocaleMethods.set_locale
    if EVENT_TYPES.include?(event)
      response_data = construct_response_data
      json_payload = construct_message(response_data)
      push_response_to_channels(json_payload)
    else
      Rails.logger.debug "[INVALID-EVENT-TYPE]: #{event} received for request: #{@params}"
      ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent.new( params: @params ).call
    end
  end

  private

  def set_current_user
    email = @params.dig(:appUser, :profile, :profileUniqueId)
    user = Account.current.user_emails.user_for_email(email)
    user.make_current if user
  end

  def construct_response_data
    case event
    when MESSAGE_RECEIVED, TASK_MODULE
      intent = ServiceBot::IntentFactory.build(:interaction, payload, '')
    when APP_CONNECTED
      # When the MS teams tenant is already connected to Freshservice and the user installs the bot,
      # an APP_CONNECTED event is triggered
      # as a response we send the existing help card(educate_user) to the user.
      intent = ServiceBot::IntentFactory.build(:static_actions, { intent_meta: { action: 'educate_user' } }, '')
    end
    intent.build_response
  end

  def construct_message(response_data)
    message = ServiceBot::ChannelMessage.new(@params)
    message.add_response_data(response_data)
    ServiceBot::MessageBlueprint.render_as_hash(message, view: message.blueprint_view).to_json
  end

  # Check if msteams account is installed with v2 version
  def v2_account?
    Account.current.msteams_v2_account?
  end

  def action
    @_action ||= payload.dig(:action)
  end

  def payload
    @payload ||= @params.dig(:message, :content, :payLoad)
  end

  def event
    @event ||= @params.dig(:event)
  end
end
