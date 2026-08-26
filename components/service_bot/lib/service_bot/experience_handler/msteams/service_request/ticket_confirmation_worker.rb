# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Msteams
      module ServiceRequest
        class TicketConfirmationWorker < BaseWorker
          sidekiq_options queue: :freshchannel_config, retry: 1

          ACTION_HANDLERS = {
            FS_SERVICE_BOT_MSTEAMS_REQUESTED_ITEM_FORM_SUBMIT_IN_DM: ServiceBot::ExperienceHandler::Msteams::ServiceRequest::TicketConfirmation::Dm,
            FS_SERVICE_BOT_MSTEAMS_REQUESTED_ITEM_FORM_SUBMIT_IN_GROUP: ServiceBot::ExperienceHandler::Msteams::ServiceRequest::TicketConfirmation::Group
          }.with_indifferent_access

          def perform(args)
            args = args.with_indifferent_access
            Account.current.users.find_by(email: args[:user_email]).make_current
            Helpdesk::Utils::LocaleMethods.set_locale
            ACTION_HANDLERS[action_id(args)].new(params: args).call
          end

          def action_id(args)
            args.dig(:action_block, :payload, :value, :data, :action_id)
          end
        end
      end
    end
  end
end
