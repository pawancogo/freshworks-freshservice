# frozen_string_literal: true
module ServiceBot::Collaboration::Constants
  # Aggregated list api
  FRESHSERVICE = 'freshservice'
  COLLAB_URL = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1"
  COLLAB_THREADS = "#{COLLAB_URL}/threads"
  QUERY_PARAMS_INCLUDE = "members,members_count,realm_channel_url,realm_thread_url"
  ADD_BOT_TO_GROUP_PARENT_URL = "#{COLLAB_URL}/group-parents"
  CREATE_COLLABORATION_URL = "#{COLLAB_URL}/messages"
  CREATE_GROUP_URL = "#{COLLAB_URL}/groups"
  RETRIEVE_MS_TEAMS_GROUPS_URL = "#{COLLAB_URL}/group-parents/-/groups"
  RETRIEVE_GROUP_PARENTS_URL = "#{COLLAB_URL}/group-parents"
  RETRIEVE_WHITELIST_GROUPS_URL = "#{COLLAB_URL}/groups/-/whitelist"
  FILTER_USERS = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/ypages/v1/search/users"
  THREAD_EXTERNAL_REPLIES = '/ext-replies'
  CREATE_MEETING_URL = "#{COLLAB_URL}/ext-meeting"
  MS_TEAMS_TOOL = "ms_teams"
  SLACK_TOOL = "slack"
  GCHAT_TOOL = "gchat"
  EMPTY_VALUE = "__"
  SLACK_CHANNELS_LIMIT = 1000
  CONVERSATION_CONTEXT_THREAD_LEVEL_TYPE = '6'
  NORMAL_MESSAGE_TYPE = '1'
  SLACK_GET_CHANNELS_MAX_LIMIT = 200
  EXPIRY_LIMIT = 1
  THREAD_EXTERNAL_REPLIES_MAX_LIMIT = 50
  MENTION_STYLE = 'style="color:#12344D"'
  ALLOWED_PLANS = %w[Enterprise Pro BusinessTeamPro].freeze
  PLAN_RESTRICTED_APIS = [:view_conversations, :create_meeting, :conversation_summary]
  RESTRICTED_ACCESS_APIS = [:create_collaboration, :view_conversations, :create_meeting, :get_meetings, :remove_meeting, :conversation_summary, :remove_thread]
  API_NEEDING_CONTEXT_ITEM = [:view_conversations, :create_collaboration, :create_meeting, :get_meetings, :remove_meeting, :conversation_summary, :remove_thread]
  COLLAB_REQUIRED_APIS = [:view_conversations, :conversation_summary, :remove_thread]
  COMMON_MENTIONS = %w[<FC_BOT_NAME: <FC_USER_NAME:]
  MS_TEAMS_MENTIONS = %w[<FC_OTHER_BOT_NAME: <FC_GROUP_NAME: <FC_TEAM_NAME:] | COMMON_MENTIONS
  SLACK_MENTIONS = %w[<FC_GROUP: <FC_SM: <FC_OTHER_BOT: <#] | COMMON_MENTIONS
  ENCODED_COMMON_MENTIONS = COMMON_MENTIONS.map { |mention| CGI.escapeHTML(mention) }
  ENCODED_MS_TEAMS_MENTIONS = MS_TEAMS_MENTIONS.map { |mention| CGI.escapeHTML(mention) }
  ENCODED_SLACK_MENTIONS = SLACK_MENTIONS.map { |mention| CGI.escapeHTML(mention) }
  IMPORT_CONVERSATIONS_LIMIT = 200
  # Reduced the limit by 2000 characters to accommodate for the template file characters
  CONVERSATION_NOTE_CHARACTER_LIMIT_IN_BYTES = 16775215
  EDITABLE_NOTE_CONTENT_DIV_CLASS = '<div class="editable-collab-note-content">'
  DIV_END_TAG = '</div>'
  COLLABORATION_TEMPLATES_PATH = 'app/views/service_bot/collaboration'
  CONVERSATION_SUMMARY_URL = "#{MlServiceConfig[:ml_base_path]}#{MlServiceConfig[:freddy_advice][:contextual_collab_summary_path]}"
  VIEW_UPDATE = 'VIEW_UPDATE'
  ALLOWED_CONTEXT_VALUES = ['tickets']
  RESPONSE_DATA = 'data'
  RESPONSE_ITEM = 'item'
  RESPONSE_FAILED = 'failed'
  RESPONSE_JOINURL = 'joinUrl'
  RESPONSE_CONVERSATION = 'conversation'
  RESPONSE_GROUP_ID = 'group_id'
  RESPONSE_ITEMS = 'items'
  IT_WORKSPACE_ACCESSIBLE_APIS = [:aggregated_list, :get_meetings, :get_group_parents, :get_groups, :create_group, :add_bot_to_group_parent, :oauth]
end
