# frozen_string_literal: true

module Ocs
  module Slack
    module DmScope
      module Message
        class UpdateHook < Channel::DmScope::Message::UpdateHook
          private

          def slack
            ServiceBot::Actions::SlackHooks.new(payload: update_payload).call if performer && servicebot_slack
          end

          def servicebot_slack
            @_servicebot_slack ||= ServiceBot::Slack::WorkspaceResource.all.first
          end

          def update_payload
            ServiceBot::Actions::HooksPayloadFactory.new(
              params: slack_params,
              template: :update_hook,
              template_params: template_params
            ).update_payload_constructed_from_params
          end

          def template_params
            TemplateParamsBuilder.new(
              channel_template_params.tap { |hsh| hsh[:error] = params[:error] if params[:error] }
            ).ticket_updated_params
          end

          def slack_params
            Rails.logger.info("UpdateHook#slack_params: params: #{params} #{servicebot_slack.inspect}")
            params.tap do |hsh|
              hsh[:channel_id] = channel_id
              hsh[:slack_response_url] = params[:performer_response_url]
            end
          end

          def channel_id
            configs = (servicebot_slack&.configs || {}).with_indifferent_access
            configs.dig(:inputs, :channel_id) || configs.dig(:channel_id)
          end
        end
      end
    end
  end
end
