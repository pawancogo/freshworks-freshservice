# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Msteams
      class TicketConfirmationMessageWorker < BaseWorker
        sidekiq_options queue: :freshchannel_config, retry: 1

        ACTION_HANDLERS = {
          FS_SERVICE_BOT_MSTEAMS_RAISE_A_TICKET_IN_GROUP: ServiceBot::ExperienceHandler::Msteams::TicketConfirmation::Group,
          FS_SERVICE_BOT_MSTEAMS_RAISE_A_TICKET_IN_DM: ServiceBot::ExperienceHandler::Msteams::TicketConfirmation::Dm
        }.with_indifferent_access

        def perform(args)
          args = args.with_indifferent_access
          Account.current.users.find(args[:user_id]).make_current
          Helpdesk::Utils::LocaleMethods.set_locale
          ACTION_HANDLERS[action_id(args)].new(params: args).call
        end

        def action_id(params)
          params.dig(:action_block, :payload, :value, :data, :action_id)
        end
      end
    end
  end
end
