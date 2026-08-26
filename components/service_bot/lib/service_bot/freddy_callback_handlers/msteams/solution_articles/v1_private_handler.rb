# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Msteams
      module SolutionArticles
        class V1PrivateHandler
          def initialize(articles:, params:)
            @articles = articles
            @params = params
          end

          def call
            post_article_suggestions
            post_feedback_buttons
          end

          private

          def post_article_suggestions
            ServiceBot::Actions::V1::PostMessage.new(payload: payload).call
          end

          def payload
            summarized_content.present? ? article_suggestions_summarized_payload : article_suggestions_payload
          end

          def summarized_content
            @params[:responses].first.dig(:intent_meta, :summarized_content)
          end

          def article_suggestions_payload
            ServiceBot::Message::PayloadFactory.new(template: :solution_articles_list, values: template_values, to: ServiceBot.email_from_params(@params), params: @params).call
          end

          def article_suggestions_summarized_payload
            ServiceBot::Message::PayloadFactory.new(template: :solution_articles_summary, values: summarized_values, to: ServiceBot.email_from_params(@params), params: @params).call
          end

          def summarized_values
            conversational_support? ? summary_params : template_values.merge(summary_params)
          end

          def summary_params
            {
              summarized_content: summarized_content,
              let_me_know: I18n.t('answer_bot.slack.let_me_know'),
              conversational_support: conversational_support?
            }
          end

          def post_feedback_buttons
            ServiceBot::Actions::V1::PostMessage.new(payload: feedback_buttons_payload).call if conversational_support? && summary_response_status?
          end

          def feedback_buttons_payload
            ServiceBot::Message::PayloadFactory.new(template: :summarised_v1_feedback_buttons, values: feedback_buttons_values, to: ServiceBot.email_from_params(@params), params: @params).call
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

          def feedback_buttons_values
            {
              conversation_id: @params[:conversation_id],
              trace_id: @params[:message_id],
              account_id: @params[:account_id],
              query_text: @params[:query_text]
            }
          end

          def conversational_support?
            @_conversational_support ||= Account.current.conversational_support_in_slack_channel? && Account.current.va_summarize_enabled?
          end

          def summary_response_status?
            @params[:responses].first.dig(:intent_meta, :status).eql?(ServiceBot::SUMMARIZATION_STATUS)
          end
        end
      end
    end
  end
end
