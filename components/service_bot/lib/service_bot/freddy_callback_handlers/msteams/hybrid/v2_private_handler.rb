# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Msteams
      module Hybrid
        class V2PrivateHandler
          include ServiceBot::Message::Scope
          include ServiceBot::Message::PayloadTypeResolver

          def initialize(params:, articles:, items:, hybrid_results:)
            @params = params
            @result_articles = articles
            @result_items = items
            @hybrid_results = hybrid_results
          end

          def call
            ask_user_to_check_dm_in_channel
            post_suggestions_to_dm
          end

          private

          def ask_user_to_check_dm_in_channel
            return if dm_scope?
            ServiceBot::Actions::PostMessage.new(payload: check_dm_payload).call
          end

          def post_suggestions_to_dm
            ServiceBot::Actions::PostMessage.new(payload: hybrid_suggestions_payload).call
          end

          def hybrid_suggestions_payload
            if Account.current.mee_msteams_streaming?
              dm_or_streaming_payload(template: :hybrid_response_list_msteams, template_params: template_values)
            else
              ServiceBot::Actions::MessagePayloadFactory.new(
                context: @params[:channel_context],
                template: :hybrid_response_list_msteams,
                template_params: template_values).teams_dm_payload
            end
          end

          def template_values
            ServiceBot::Msteams::TemplateValues::Hybrid.new(template_params: template_params).call
          end

          def template_params
            {
              params: @params,
              result_articles: @result_articles,
              result_items: @result_items,
              hybrid_results: @hybrid_results,
              scope: 'DM'
            }
          end

          def check_dm_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: @params[:channel_context],
              template: :msteams_redirect_to_tab,
              template_params: { message_tab_url: ServiceBot::FreddyCallbackHandlers::Msteams::DeepLinkUrlHelper.message_tab_url, message: I18n.t('answer_bot.templates.check_dm_msteams') }
            ).teams_channel_payload
          end
        end
      end
    end
  end
end
