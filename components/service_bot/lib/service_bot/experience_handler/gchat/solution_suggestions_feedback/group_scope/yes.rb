# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Gchat
      module SolutionSuggestionsFeedback
        module GroupScope
          class Yes
            include ServiceBot::ExperienceHandler::Gchat::ChannelContext

            def initialize(params:)
              @params = params.with_indifferent_access
            end

            def call
              # Thank-you card is returned synchronously from SolutionSuggestionsFeedback#gchat_sync_response_or_empty
              disable_thumbs_on_original_card
            end

            private

            def disable_thumbs_on_original_card
              ServiceBot::Gchat::FeedbackMessageUpdater.call(
                channel_context: channel_context,
                trace_id: preserved_context['trace_id'],
                group_scope: true,
                disable_raise_ticket: true,
                experience_params: @params
              )
            end
          end
        end
      end
    end
  end
end
