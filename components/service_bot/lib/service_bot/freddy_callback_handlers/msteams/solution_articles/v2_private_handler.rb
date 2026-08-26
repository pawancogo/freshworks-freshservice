# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Msteams
      module SolutionArticles
        class V2PrivateHandler
          include ServiceBot::Message::Scope
          include ServiceBot::Message::PayloadTypeResolver
          SUGGESTION_COUNT = 3

          def initialize(articles:, params:)
            @articles = articles
            @params = params
          end

          def call
            ask_user_to_check_dm_in_channel
            post_context_switch_event_to_freddy
            post_article_suggestions_to_dm
            post_feedback_buttons
          end

          private

          def ask_user_to_check_dm_in_channel
            return if dm_scope?
            ServiceBot::Actions::PostMessage.new(payload: ask_user_to_check_dm_payload).call
          end

          def ask_user_to_check_dm_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: @params[:channel_context],
              template: check_dm_template,
              template_params: { message_tab_url: ServiceBot::FreddyCallbackHandlers::Msteams::DeepLinkUrlHelper.message_tab_url, message: check_dm_message }
            ).teams_channel_payload
          end

          def post_article_suggestions_to_dm
            ServiceBot::Actions::PostMessage.new(payload: payload).call
          end

          def payload
            summarized_content.present? ? article_suggestions_summarized_payload : article_suggestions_payload
          end

          def article_suggestions_payload
            if Account.current.mee_msteams_streaming?
              dm_or_streaming_payload(template: :channel_solution_articles_list, template_params: template_values)
            else
              ServiceBot::Actions::MessagePayloadFactory.new(
                context: @params[:channel_context],
                template: :channel_solution_articles_list,
                template_params: template_values
              ).teams_dm_payload
            end
          end

          def article_suggestions_summarized_payload
            if Account.current.mee_msteams_streaming?
              dm_or_streaming_payload(template: :channel_solution_articles_summary, template_params: summarized_values)
            else
              ServiceBot::Actions::MessagePayloadFactory.new(
                context: @params[:channel_context],
                template: :channel_solution_articles_summary,
                template_params: summarized_values
              ).teams_dm_payload
            end
          end

          def summarized_values
            conversational_support? ? summarized_responses_params : template_values.merge(summarized_responses_params)
          end

          def template_values
            ServiceBot::Msteams::TemplateValues::SolutionArticles.new(params: template_params).call
          end

          def template_params
            {
              params: @params,
              result_articles: @articles,
              scope: 'DM'
            }
          end

          def summarized_content
            @params[:responses].first.dig(:intent_meta, :summarized_content)
          end

          def summarized_responses_params
            {
              summarized_content: summarized_content,
              message: I18n.t('answer_bot.slack.let_me_know'),
              spacing: "ExtraLarge",
              context_switch_message: context_switch_message,
              show_ai_disclaimer: conversational_support? && summary_response_status?,
              show_citations: Account.current.virtual_agent_v3?,
              solution_articles: template_values[:solution_articles],
              conversation_id: @params[:conversation_id],
              trace_id: @params[:message_id],
              external_articles: external_articles
            }
          end

          def post_feedback_buttons
            ServiceBot::Actions::PostMessage.new(payload: feedback_buttons_payload).call if conversational_support? && (summary_response_status? && Account.current.virtual_agent_v3?)
          end

          def feedback_buttons_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: @params[:channel_context],
              template: :summarised_feedback_controls,
              template_params: feedback_buttons_params
            ).teams_dm_payload
          end

          def feedback_buttons_params
            {
              trace_id: @params[:message_id],
              conversation_id: @params[:conversation_id],
              scope: @params[:channel_context][:scope],
              query_text: @params[:query_text],
            }
          end

          def conversational_support?
            @_conversational_support ||= Account.current.conversational_support_in_slack_channel? && Account.current.va_summarize_enabled?
          end

          def summary_response_status?
            @params[:responses].first.dig(:intent_meta, :status).eql?(ServiceBot::SUMMARIZATION_STATUS)
          end

          def context_switch_message
            ServiceBot::FreddyCallbackHandlers::Msteams::ContextSwitchMessageBuilder.new(params: @params).call
          end

          def msteams_conversational_support?
            @_conversational_support ||= Account.current.conversational_support_in_msteams_channel? && Account.current.va_summarize_enabled?
          end

          def post_context_switch_event_to_freddy
            ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent.new(params: @params).call
          end

          def check_dm_message
            msteams_conversational_support? ? I18n.t('answer_bot.templates.access_control_check_dm_msg') : I18n.t('answer_bot.templates.check_dm_msteams')
          end

          def check_dm_template
            msteams_conversational_support? ? :text_message : :msteams_redirect_to_tab
          end

          def external_articles
            articles = @params[:responses].first.dig(:intent_meta, :articles) || []
            articles.filter_map do |article|
              next unless article[:source_type].eql?('external')
              article[:document_uri] ? article.merge(document_uri: Addressable::URI.parse(article[:document_uri]).normalize.to_s) : article
            end
          end
        end
      end
    end
  end
end
