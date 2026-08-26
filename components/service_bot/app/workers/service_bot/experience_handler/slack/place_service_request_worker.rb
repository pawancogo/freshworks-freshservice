# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Slack::PlaceServiceRequestWorker < BaseWorker
  sidekiq_options queue: :freshchannel_config, retry: 0

  ACTION_HANDLERS = {
    FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_SAVE_IN_DM_SUBMIT: ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit,
    FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_SAVE_IN_GROUP_SUBMIT: ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit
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
