# frozen_string_literal: true

module Ocs
  module MsTeams
    module DmScope
      module Message
        class UpdateHook < Channel::DmScope::Message::UpdateHook
          private

          def ms_teams
            ServiceBot::Actions::TeamsHooks.new(payload: update_payload).call if performer && servicebot_teams
          end

          def update_payload
            ServiceBot::Actions::HooksPayloadFactory.new(
              params: teams_params,
              template: :ticket_created_notification_msteams,
              template_params: template_params
            ).update_payload_constructed_for_teams_from_params
          end

          def template_params
            TemplateParamsBuilder.new(
              channel_template_params.tap { |hsh| hsh[:error] = params[:error] if params[:error] }
            ).ticket_updated_params
          end

          def teams_params
            params.tap do |hsh|
              hsh[:performer_action_reply_to_id] = params[:performer_action_reply_to_id]
              hsh[:user_email] = performer.email
            end
          end

          def servicebot_teams
            @_servicebot_teams ||= Account.current.installed_app_data(:msteams)
          end
        end
      end
    end
  end
end
