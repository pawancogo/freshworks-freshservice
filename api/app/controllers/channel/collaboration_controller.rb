# frozen_string_literal: true
class Channel::CollaborationController < ApiApplicationController
  before_action :check_validation
  before_action :delegator_validation
  skip_before_action :load_object

  [:aggregated_list, :get_group_parents, :get_groups, :create_group, :add_bot_to_group_parent, :create_collaboration, :view_conversations, :conversation_summary, :create_meeting, :get_meetings, :remove_meeting, :remove_thread].each do |method_name|
    define_method method_name do
      execute_action
    end
  end

  def oauth
    enrich_slack_workspace_id
    args = {
      request: request,
      params: params,
      consent_bypass: true
    }
    redirect_url = params[:tool].eql?(ServiceBot::Collaboration::Constants::MS_TEAMS_TOOL) ?
                     IntegrationServices::Services::ServiceBot::MsteamsOauthUrlGenerator.new(**args).call :
                     IntegrationServices::Services::ServiceBot::SlackOauthUrlGenerator.new(**args).call
    redirect_to redirect_url
  end

  private

  def enrich_slack_workspace_id
    return if params[:tool].eql?(ServiceBot::Collaboration::Constants::MS_TEAMS_TOOL) || params[:workspace_id].present?

    params[:workspace_id] = ::Config.collaboration&.config&.dig(:slack, :workspace_id)
  end

  def check_validation
    collaboration_validation = CollaborationValidation.new(params, action)
    render_errors(collaboration_validation.errors, collaboration_validation.error_options) unless collaboration_validation.valid?
  end

  def delegator_validation
    delegator_validation = CollaborationDelegator.new(params, action)
    render_errors(delegator_validation.errors, delegator_validation.error_options) unless delegator_validation.valid?
  end

  COMMON_HANDLERS = {
    ms_teams: {
      aggregated_list: ServiceBot::Collaboration::GetThreads,
      create_collaboration: ServiceBot::Msteams::Collaboration::CreateCollaboration,
      get_group_parents: ServiceBot::Actions::GroupParents,
      get_groups: ServiceBot::Actions::MsteamsGroups,
      create_group: ServiceBot::Msteams::Collaboration::CreateGroup,
      add_bot_to_group_parent: ServiceBot::Msteams::Collaboration::AddBotToGroupParent,
      view_conversations: ServiceBot::Collaboration::ViewConversations,
      conversation_summary: ServiceBot::Collaboration::ConversationSummaryHandler,
      create_meeting: ServiceBot::Msteams::Collaboration::CreateMeetingWithUsers,
      get_meetings: ServiceBot::Collaboration::GetMeetings,
      remove_meeting: ServiceBot::Collaboration::RemoveMeeting,
      remove_thread: ServiceBot::Collaboration::RemoveThread
    },
    slack: {
      aggregated_list: ServiceBot::Collaboration::GetThreads,
      create_collaboration: ServiceBot::Slack::Collaboration::CreateCollaboration,
      get_groups: ServiceBot::Actions::SlackUserGroupsWithCursor,
      create_group: ServiceBot::Slack::Collaboration::CreateGroupWithUsers,
      add_bot_to_group_parent: ServiceBot::Slack::Collaboration::AddBotToChannel,
      view_conversations: ServiceBot::Collaboration::ViewConversations,
      conversation_summary: ServiceBot::Collaboration::ConversationSummaryHandler,
      remove_thread: ServiceBot::Collaboration::RemoveThread
    }
  }.with_indifferent_access

  def execute_action
    handler = COMMON_HANDLERS.dig(params[:tool], action)
    params.merge!(request_id: request.uuid) if action.eql?(:conversation_summary)
    args = [params]
    response = handler.new(*args).call
    render_data(response.body, status: response.status)
  end
end
