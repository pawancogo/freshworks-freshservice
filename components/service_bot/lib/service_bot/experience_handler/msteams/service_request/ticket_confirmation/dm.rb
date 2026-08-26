# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class ServiceBot::ExperienceHandler::Msteams::ServiceRequest::TicketConfirmation::Dm
  include ServiceBot::ExperienceHandler::Msteams::ServiceRequest::Helper
  include ServiceBot::ExperienceHandler::Msteams::PayloadHelper

  def initialize(params:)
    @params = params
  end

  def call
    send_feature_based_notification
  end

  private

  def send_feature_based_notification
    params = { message: I18n.t("answer_bot.sr_created"), ticket: ticket, user_email: User.current.email, item_name: item.name, ext_conversation_id: @params[:ext_conversation_id], ext_conversation_type: @params[:ext_conversation_type] }
    if chatgpt_enabled?
      ServiceBot::Msteams::SrCreatedMessage.new(params: params).call
    else
      ServiceBot::Msteams::Notifications::TicketUpdateNotification.new(params).call
    end
  end

  def chatgpt_enabled?
    FreddyConfigs.va_summary_enabled? && Account.current.servicebot_chatgpt?
  end
end
