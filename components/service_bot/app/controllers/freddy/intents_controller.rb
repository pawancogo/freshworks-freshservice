  # frozen_string_literal: true

  module Freddy
    class IntentsController < ApplicationController
      wrap_parameters false
      include ServiceBot::AuthorizationHelper

      FREDDY_CALLBACK_HANDLER = {
        SLACK: {
          app_mention: ServiceBot::FreddyCallbackHandlers::Slack::AppMention,
          message_received: ServiceBot::FreddyCallbackHandlers::Slack::MessageReceived
        },
        MS_TEAMS: {
          message_received: ServiceBot::FreddyCallbackHandlers::Msteams::MessageReceived,
          app_mention: ServiceBot::FreddyCallbackHandlers::Msteams::MessageReceived
        }
      }.with_indifferent_access.freeze

      skip_before_action :check_privilege, :verify_authenticity_token
      before_action :authenticate, :validate_user, :track_metrics, :set_current_portal, only: [:create]
      before_action :set_locale, if: -> { set_locale? }

      # POST  domain.freshservice.com/service_bot/freddy/intent
      def create
        set_freddy_trace
        handle_message_delay
        FREDDY_CALLBACK_HANDLER[channel_type][event].new(params: params).call
        head :accepted
      end

      private

      # Filters that renders or redirects
      def validate_user
        return if channel_user && channel_user.make_current
        render json: { error: :user_not_found }, status: :not_found
      end

      def set_freddy_trace
        ServiceBot::Freddy::Trace.new(trace_id: params[:message_id]).init
      end

      def channel_user
        @_channel_user ||= Account.current.user_emails.user_for_email(profile_unique_id)
      end

      def profile_unique_id
        params[:channel_context][:user_email] || User.current.try(:email)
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
        channel_type.eql?('SLACK') || (channel_type.eql?('MS_TEAMS') && Account.current.msteams_v2_account?) || channel_type.eql?('GCHAT')
      end
    end
  end
