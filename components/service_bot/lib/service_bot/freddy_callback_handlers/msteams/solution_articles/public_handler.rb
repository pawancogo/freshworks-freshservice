# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Msteams
      module SolutionArticles
        class PublicHandler
          def initialize(params:, articles:)
            @params = params
            @articles = articles
          end

          def call
            post_article_suggestions
            post_feedback_buttons
          end

          private

          def post_article_suggestions
            ServiceBot::Actions::PostMessage.new(payload: articles_payload).call
          end

          def articles_payload
            summarized_content.present? ? article_suggestions_summarized_payload : article_suggestions_payload
          end

          def article_suggestions_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: @params[:channel_context],
              template: :channel_solution_articles_list,
              template_params: template_values
            ).teams_channel_payload
          end

          def template_values
            ServiceBot::Msteams::TemplateValues::SolutionArticles.new(params: template_params).call
          end

          def template_params
            {
              params: @params,
              result_articles: @articles,
              scope: 'GROUP'
            }
          end

          def post_feedback_buttons
            ServiceBot::Actions::PostMessage.new(payload: feedback_buttons_payload).call if summary_response_status? && (Account.current.va_summarize_enabled? && Account.current.virtual_agent_v3?)
          end

          def feedback_buttons_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: @params[:channel_context],
              template: :summarised_feedback_controls,
              template_params: feedback_buttons_params
            ).teams_channel_payload
          end

          def feedback_buttons_params
            {
              trace_id: @params[:message_id],
              conversation_id: @params[:conversation_id],
              scope: @params[:channel_context][:scope],
              query_text: @params[:query_text],
            }
          end

          def summary_response_status?
            @params[:responses].first.dig(:intent_meta, :status).eql?(ServiceBot::SUMMARIZATION_STATUS)
          end

          def summarized_content
            @params[:responses].first.dig(:intent_meta, :summarized_content)
          end

          def article_suggestions_summarized_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: @params[:channel_context],
              template: :channel_solution_articles_summary,
              template_params: summarized_responses_params
            ).teams_channel_payload
          end

          def summarized_responses_params
            {
              summarized_content: summarized_content,
              show_ai_disclaimer: summary_response_status?,
              show_citations: Account.current.virtual_agent_v3?,
              solution_articles: template_values[:solution_articles],
              conversation_id: @params[:conversation_id],
              trace_id: @params[:message_id]
            }
          end
        end
      end
    end
  end
end
