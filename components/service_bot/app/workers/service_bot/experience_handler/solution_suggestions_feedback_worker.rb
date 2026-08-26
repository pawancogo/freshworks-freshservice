# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    class SolutionSuggestionsFeedbackWorker < BaseWorker
      sidekiq_options queue: :freshchannel_config, retry: 1

      ACTION_HANDLERS = {
        FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES: ServiceBot::ExperienceHandler::Slack::SolutionSuggestionsFeedback::GroupScope::Yes,
        FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_NO: ServiceBot::ExperienceHandler::Slack::SolutionSuggestionsFeedback::GroupScope::No,
        FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES: ServiceBot::ExperienceHandler::Slack::SolutionSuggestionsFeedback::DmScope::Yes,
        FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO: ServiceBot::ExperienceHandler::Slack::SolutionSuggestionsFeedback::DmScope::No,
        FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES: ServiceBot::ExperienceHandler::Msteams::SolutionSuggestionsFeedback::ThumbsUp,
        FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_NO: ServiceBot::ExperienceHandler::Msteams::SolutionSuggestionsFeedback::ThumbsDown,
        FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES: ServiceBot::ExperienceHandler::Msteams::SolutionSuggestionsFeedback::ThumbsUp,
        FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO: ServiceBot::ExperienceHandler::Msteams::SolutionSuggestionsFeedback::ThumbsDown,
        FS_SERVICE_BOT_GCHAT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES: ServiceBot::ExperienceHandler::Gchat::SolutionSuggestionsFeedback::GroupScope::Yes,
        FS_SERVICE_BOT_GCHAT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_NO: ServiceBot::ExperienceHandler::Gchat::SolutionSuggestionsFeedback::GroupScope::No,
        FS_SERVICE_BOT_GCHAT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES: ServiceBot::ExperienceHandler::Gchat::SolutionSuggestionsFeedback::DmScope::Yes,
        FS_SERVICE_BOT_GCHAT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO: ServiceBot::ExperienceHandler::Gchat::SolutionSuggestionsFeedback::DmScope::No

      }.with_indifferent_access

      SERVICE_BOT_APPS = {
        SLACK: {
          action_id: -> (params) { params.dig('action_block', 'action_id') },
        },
        MS_TEAMS: {
          action_id: -> (params) { params.dig('action_block', 'payload', 'value', 'action_id') },
        },
        GCHAT: {
          action_id: -> (params) { params.dig('action_block', 'action_id') }
        }
      }.with_indifferent_access

      def perform(args)
        set_current_user(args[:params].with_indifferent_access)
        ACTION_HANDLERS[action_id(args[:params])].new(params: args[:params]).call
      end

      def action_id(params)
        SERVICE_BOT_APPS[params['channel_type']][:action_id].call(params)
      end
    end
  end
end
