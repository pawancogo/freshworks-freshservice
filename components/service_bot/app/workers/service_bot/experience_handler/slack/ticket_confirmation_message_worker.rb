# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Slack::TicketConfirmationMessageWorker < BaseWorker
  sidekiq_options queue: :freshchannel_config, retry: 1

  ACTION_HANDLERS = {
    FS_SERVICE_BOT_CREATE_TICKET_ACTION_IN_GROUP: ServiceBot::ExperienceHandler::Slack::TicketConfirmation::GroupScope,
    FS_SERVICE_BOT_CREATE_TICKET_ACTION_IN_DM: ServiceBot::ExperienceHandler::Slack::TicketConfirmation::DmScope
  }.with_indifferent_access

  def perform(args)
    set_current_user(args)
    set_locale
    ACTION_HANDLERS[action_id(args[:params])].new(payload: args[:params]).call
  end

  def action_id(params)
    params['action_block']['action_id']
  end

  def set_locale
    Helpdesk::Utils::LocaleMethods.set_locale
  end
end
