# frozen_string_literal: true

module ServiceBot
  module Channel
    module A3
      class IntentsController < ServiceBot::ApplicationController
        wrap_parameters false
        include ServiceBot::AuthorizationHelper
        include Helpdesk::Utils::LocaleMethods

        A3_CALLBACK_HANDLER = {
          support_portal: {
            message_received: ServiceBot::A3CallbackHandlers::Portal::MessageReceived
          },
          SLACK: {
            message_received: ServiceBot::A3CallbackHandlers::Slack::MessageReceived,
            app_mention: ServiceBot::A3CallbackHandlers::Slack::AppMention
          },
          MS_TEAMS: {
            message_received: ServiceBot::A3CallbackHandlers::Msteams::MessageReceived,
            app_mention: ServiceBot::A3CallbackHandlers::Msteams::MessageReceived
          }
        }.with_indifferent_access.freeze

        skip_before_action :check_privilege, :verify_authenticity_token, :build_object, raise: false
        before_action :authenticate, :track_metrics, :set_current_portal, only: [:create]
        before_action :set_locale, if: -> { set_locale? }

        # POST  domain.freshservice.com/api/channel/service_bot/a3/intent
        def create
          handle_message_delay
          A3_CALLBACK_HANDLER[channel_type][event].new(params: params).call
          head :accepted
        end

        private

        def handle_message_delay
          ServiceBot::LoadingEvent.new(channel_context: channel_context).handle_message_delay
        end

        def channel_context
          params[:metadata][:channel_context]
        end

        def channel_type
          channel_context[:channel_type]
        end

        def event
          channel_context[:event_type]
        end

        def track_metrics
          VirtualAgent::Metrics.new(
            type: event.to_s.upcase,
            params: metrics_params,
            source: channel_type.downcase
          ).call
        end

        def metrics_params
          params.to_unsafe_h.with_indifferent_access.merge(
            user_id: params[:product_user_id],
            channel_context: channel_context
          )
        end

        def set_locale?
          channel_type.eql?('support_portal')
        end

        def set_current_portal
          Account.current.main_portal_from_cache.make_current
        end
      end
    end
  end
end
