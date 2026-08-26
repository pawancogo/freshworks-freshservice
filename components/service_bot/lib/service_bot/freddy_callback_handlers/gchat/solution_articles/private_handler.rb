# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      module SolutionArticles
        class PrivateHandler
          include ServiceBot::FreddyCallbackHandlers::Gchat::SolutionArticles::Payload
          include ServiceBot::Message::Gchat::StreamingMessageHandler

          def initialize(articles:, params:)
            @articles = articles
            @params = params
          end

          def call
            ask_user_to_check_dm_in_channel
            set_va_scope_switch_metadata_in_redis
            post_context_switch_event_to_freddy
            post_article_suggestions_to_dm
          end

          private

          # ask user to check dm
          def ask_user_to_check_dm_in_channel
            return if @params[:channel_context][:scope].eql?('DM')
            post_or_update_message(ask_user_to_check_dm_payload)
          end

          def ask_user_to_check_dm_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: @params[:channel_context],
              template: :gchat_simple_message,
              template_params: {
                message: check_dm_message
              }
            ).channel_payload
          end

          # post article suggestions in dm — replaces the typing card streamed by
          # +Gchat::LoadingIntentHandler+ when its FreshConnect msg id is cached, otherwise POSTs fresh.
          def post_article_suggestions_to_dm
            post_or_update_message(post_article_suggestions_payload)
          end

          def post_article_suggestions_payload
            article_suggestions.dm_payload.merge(options: ServiceBot.prevent_unfurl, reference_id: va_scope_switch_ref_id)
          end

          def public?
            false
          end

          # Since Group messages also invoke private_handler, hardcoding scope to avoid action failures in DM
          def scope
            'DM'
          end

          def post_context_switch_event_to_freddy
            return if dm_thread_support_enabled?
            ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent.new(params: @params).call
          end

          def check_dm_message
            I18n.t('integrations.service_bot.gchat.article_private_message')
          end

          def va_scope_switch_ref_id
            dm_thread_support_enabled? ? ServiceBot.va_scope_switch_ref_id(@params[:conversation_id]) : nil
          end

          def dm_thread_support_enabled?
            @params[:channel_context][:scope].eql?('GROUP') && Account.current.va_summarize_enabled?
          end

          def set_va_scope_switch_metadata_in_redis
            return unless dm_thread_support_enabled?
            ServiceBot::VaContextSwitchDataStore.new(params: @params).call
          end
        end
      end
    end
  end
end
