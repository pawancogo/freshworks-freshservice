# frozen_string_literal: true
module ServiceBot
  module Channel
    module Freddy
      class IntentsController < ServiceBot::ApplicationController
        wrap_parameters false
        include ServiceBot::AuthorizationHelper
        include Helpdesk::Utils::LocaleMethods

        FREDDY_CALLBACK_HANDLER = {
          SLACK: {
            app_mention: ServiceBot::FreddyCallbackHandlers::Slack::AppMention,
            message_received: ServiceBot::FreddyCallbackHandlers::Slack::MessageReceived
          },
          MS_TEAMS: {
            message_received: ServiceBot::FreddyCallbackHandlers::Msteams::MessageReceived,
            app_mention: ServiceBot::FreddyCallbackHandlers::Msteams::MessageReceived
          },
          support_portal:{
            message_received: ServiceBot::FreddyCallbackHandlers::Portal::MessageReceived
          },
          GCHAT: {
            app_mention: ServiceBot::FreddyCallbackHandlers::Gchat::AppMention,
            message_received: ServiceBot::FreddyCallbackHandlers::Gchat::MessageReceived
          }
        }.with_indifferent_access.freeze

        skip_before_action :check_privilege, :verify_authenticity_token, :build_object, raise: false
        before_action :authenticate, :track_metrics, :set_current_portal, only: [:create]
        before_action :set_locale, if: -> { set_locale? }

        # POST  domain.freshservice.com/api/channel/service_bot/freddy/intent
        def create
          set_freddy_trace
          handle_message_delay
          FREDDY_CALLBACK_HANDLER[channel_type][event].new(params: params).call
          head :accepted
        end

        private

        def set_freddy_trace
          ServiceBot::Freddy::Trace.new(trace_id: params[:message_id]).init
        end

        def event
          params[:channel_context][:event_type]
        end

        def channel_type
          params[:channel_context][:channel_type]
        end

        def set_current_portal
          Account.current.main_portal_from_cache.make_current
        end

        def track_metrics
          VirtualAgent::Metrics.new(type: event, params: params, source: channel_type.downcase).call
        end

        def handle_message_delay
          return unless gen_ai_intent?
          ServiceBot::LoadingEvent.new(channel_context: params[:channel_context]).handle_message_delay
        end

        def dm_scope?
          params.dig(:channel_context, :scope).eql?('DM')
        end

        def intent_type
          params.dig(:responses, 0, :intent_type)
        end

        def gen_ai_intent?
          gen_ai_intent_types = ServiceBot::GEN_AI_INTENT_TYPES.dup
          gen_ai_intent_types += %w[smalltalk static_actions] if Account.current.virtual_agent_v3?
          Account.current.va_summarize_enabled? && intent_type.in?(gen_ai_intent_types) && (channel_conversational_support? || dm_scope?)
        end

        def channel_conversational_support?
          (channel_type.eql?('SLACK') && Account.current.conversational_support_in_slack_channel?) || (channel_type.eql?('MS_TEAMS') && Account.current.conversational_support_in_msteams_channel?)
        end

        def set_locale?
          channel_type.eql?('SLACK') || (channel_type.eql?('MS_TEAMS') && Account.current.msteams_v2_account?) || channel_type.eql?('support_portal') || channel_type.eql?('GCHAT')
        end
      end
    end
  end
end
