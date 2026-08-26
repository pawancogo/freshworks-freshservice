# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Portal
      class SolutionArticlesIntent < BaseIntent
        private

        def template_name
          should_process_articles? ? :solution_article : :simple_message
        end

        def template_params
          {}.tap do |params|
            if should_process_articles? && summary_response_status?
              params[:feedback] = :feedback_and_raise_ticket
            elsif need_more_context?
              return { need_more_context: true }
            else
              params[:message] = I18n.t('answer_bot.templates.raise_a_ticket_message')
              params[:raise_a_ticket] = true
            end
          end
        end

        def should_process_articles?
          @should_process_articles ||= summarization_status_valid? && content_available?
        end

        def content_available?
          articles.present? || summarized_content.present?
        end

        def need_more_context?
          articles.blank? && %w[SORRY_RESPONSE NEED_MORE_CONTEXT_RESPONSE].include?(intent_meta[:status])
        end

        def summarization_status_valid?
          summarization_status.in?(ServiceBot::FREDDY_GENAI_SA_STATUSES)
        end

        def articles
          @_articles ||= intent_meta[:articles]
        end

        def summarized_content
          @_summarized_content ||= intent_meta[:summarized_content]
        end

        def summarization_status
          @_summarization_status ||= intent_meta[:status]
        end

        def summary_response_status?
          intent_meta[:status].eql?(ServiceBot::SUMMARIZATION_STATUS)
        end
      end
    end
  end
end
