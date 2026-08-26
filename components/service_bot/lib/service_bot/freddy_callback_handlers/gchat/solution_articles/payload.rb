# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      module SolutionArticles
        module Payload
          include ServiceBot::FreddyCallbackHandlers::Gchat::Common
          SUGGESTION_COUNT = 3

          private

          def article_suggestions_summarized
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :gchat_kbase_articles_summary,
              template_params: {
                summarized_content: ServiceBot::Gchat::SummarizedContentFormatter.call(summarized_content),
                public: public?,
                citations: true,
                context_switch_message: context_switch_message,
                articles: suggested_articles,
                external_articles: external_articles,
                article_citation_links: article_citation_links,
                query_text: @params[:query_text],
                user_handle: user_handle,
              }.merge(template_common_values(scope, feedback_property: 'solutions').merge(summarized_template_params))
            )
          end

          def article_suggestions_list
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :gchat_kbase_articles_list,
              template_params: {
                articles: suggested_articles,
                public: public?,
              }.merge(template_common_values(scope, feedback_property: 'solutions')).merge(template_values).merge(list_feedback_controls)
            )
          end

          def user_handle
            "@#{User.current.email.split('@').first}"
          end

          def article_suggestions
            summarized_content.present? ? article_suggestions_summarized : article_suggestions_list
          end

          def summarized_content
            @params[:responses].first.dig(:intent_meta, :summarized_content)
          end

          def suggested_articles
            @articles[0, SUGGESTION_COUNT]
          end

          def template_values
            ServiceBot::TemplateValues::SolutionArticles.new(params: params).call
          end

          def params
            {
              params: @params,
              result_articles: @articles
            }
          end
          def summarized_template_params
            template_values.merge(list_feedback_controls)
          end

          def list_feedback_controls
            base = template_values[:feedback_controls] || {}
            {
              feedback_controls: base.merge(
                show_thumbs_up: true,
                show_thumbs_down: true
              )
            }
          end

          def context_switch?
            @params[:channel_context][:scope].eql?('GROUP') && !public?
          end

          def context_switch_message
            ServiceBot::FreddyCallbackHandlers::Gchat::ContextSwitchMessageBuilder.new(params: @params).call if context_switch?
          end

          def external_articles
            @params[:responses].first.dig(:intent_meta, :articles).select { |article| article[:source_type] == 'external' }
          end

          def article_citation_links
            trace = trace_id
            conv = @params[:conversation_id]
            internal = (suggested_articles || []).map do |a|
              {
                text: "📖 #{a.title}",
                url: "#{a.direct_url}#{a.external? ? '' : "?trace_id=#{trace}&conversation_id=#{conv}"}"
              }
            end
            external = (external_articles || []).map do |a|
              {
                text: "📖 #{a[:title_text].to_s.gsub('<', '&lt;').gsub('>', '&gt;')}",
                url: a[:document_uri].to_s
              }
            end
            internal + external
          end
        end
      end
    end
  end
end
