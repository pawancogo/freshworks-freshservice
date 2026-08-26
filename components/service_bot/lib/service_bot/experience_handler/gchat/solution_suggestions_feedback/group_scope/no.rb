# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Gchat
      module SolutionSuggestionsFeedback
        module GroupScope
          class No
            include ServiceBot::ExperienceHandler::Gchat::ChannelContext
            include ServiceBot::ExperienceHandler::Gchat::SolutionSuggestionsFeedback::NotHelpfulFollowUp

            def initialize(params:)
              @params = params.with_indifferent_access
            end

            def call
              conv_summary_from_freddy
              disable_feedback_controls_on_original_card
              post_not_helpful_follow_up(group_scope: true)
            end

            private

            def disable_feedback_controls_on_original_card
              ServiceBot::Gchat::FeedbackMessageUpdater.call(
                channel_context: channel_context,
                trace_id: preserved_context['trace_id'],
                group_scope: true,
                disable_raise_ticket: true,
                experience_params: @params
              )
            end

            def conv_summary_from_freddy
              ServiceBot::Freddy::ConvSummary.new(params: @params.merge(conversation_id: preserved_context['conversation_id'])).call
            end
          end
        end
      end
    end
  end
end
