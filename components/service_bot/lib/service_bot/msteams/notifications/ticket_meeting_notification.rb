# frozen_string_literal: true
class ServiceBot::Msteams::Notifications::TicketMeetingNotification
  include ServiceBot::Msteams::Notifications::TicketNotificationHelper
  def initialize(args)
    @params = args
  end

  def call
    send_ticket_meeting_notification
  end

  private

  def send_ticket_meeting_notification
    users_list = @params.delete(:users_list)
    users_list.map do |user|
      @user_email = user
      ServiceBot::Actions::PostMessage.new(payload: payload, send_as: user).call
    end
  end

  def payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: dm_context,
      template: :meeting_notification_template,
      template_params: @params
    ).teams_dm_payload
  end
end
