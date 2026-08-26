# frozen_string_literal: true
require 'spec_helper'

RSpec.describe VirtualAgent::Metrics, type: :helper do

  SLACK_ACTION_IDS = %w( app_home_opened SERVICEBOT_HOME_PAGE_LOAD SERVICEBOT_APP_HOME_PAGE_APPROVALS_FILTER
                      SERVICEBOT_APP_HOME_PAGE_NEXT SERVICEBOT_APP_HOME_PAGE_PREVIOUS VIEW_DASHBOARD FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES
                      FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_NO FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES
                      FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO create_ticket_servicebot_global create_ticket_servicebot
                      FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP FS_SERVICE_BOT_RAISE_A_TICKET_IN_DM FS_SERVICE_BOT_CREATE_TICKET_ACTION_IN_DM
                      FS_SERVICE_BOT_CREATE_TICKET_ACTION_IN_GROUP FS_SERVICE_BOT_TICKET_GROUP_FIELD_CHANGED_IN_GROUP FS_SERVICE_BOT_TICKET_AGENT_FIELD_CHANGED_IN_GROUP
                      FS_SERVICE_BOT_TICKET_AGENT_FIELD_CHANGED_IN_DM FS_SERVICE_BOT_TICKET_NESTED_FIELD_CHANGED_IN_GROUP FS_SERVICE_BOT_TICKET_NESTED_FIELD_CHANGED_IN_DM
                      FS_SERVICE_BOT_RAISE_TICKET_FEEDBACK_IN_DM FS_SERVICE_BOT_PLACE_SERVICE_REQUEST_IN_DM FS_SERVICE_BOT_PLACE_SERVICE_REQUEST_IN_GROUP
                      FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_OPEN_IN_DM_CONTINUE FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_OPEN_IN_GROUP_CONTINUE
                      FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_SAVE_IN_DM_SUBMIT FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_SAVE_IN_GROUP_SUBMIT
                      FS_SERVICE_BOT_SERVICE_REQUEST_NESTED_FIELD_CHANGED_IN_GROUP FS_SERVICE_BOT_SERVICE_REQUEST_NESTED_FIELD_CHANGED_IN_DM
                      FS_SERVICE_BOT_OPEN_REPLY_MODAL_IN_DM FS_SERVICE_BOT_OPEN_PRIVATE_NOTE_MODAL_IN_DM FS_SERVICE_BOT_SLACK_OPEN_UPDATE_TICKET_MODAL_IN_DM
                      FS_SERVICE_BOT_SLACK_UPDATE_TICKET_PROPERTIES_IN_DM FS_SERVICE_BOT_SEARCH_SERVICE_ITEMS_IN_DM FS_SERVICE_BOT_MORE_SERVICE_ITEMS_IN_DM
                      FS_SERVICE_BOT_SEARCH_SOLUTION_ARTICLES_IN_DM FS_SERVICE_BOT_MORE_SOLUTION_ARTICLES_IN_DM FS_SERVICE_BOT_SLACK_OPEN_APPROVAL_STATUS_MODAL_IN_DM
                      FS_SERVICE_BOT_SLACK_OPEN_REQUESTED_ITEMS_MODAL FS_SERVICE_BOT_SLACK_OPEN_APPROVE_MODAL_IN_DM FS_SERVICE_BOT_SLACK_OPEN_REJECT_MODAL_IN_DM
                      FS_SERVICE_BOT_SLACK_APPROVAL_REJECT_IN_DM FS_SERVICE_BOT_SLACK_APPROVAL_APPROVE_IN_DM
                      FS_SERVICE_BOT_SEARCH_SERVICE_ITEMS_IN_GROUP FS_SERVICE_BOT_MORE_SERVICE_ITEMS_IN_GROUP FS_SERVICE_BOT_SEARCH_SOLUTION_ARTICLES_IN_GROUP
                      FS_SERVICE_BOT_MORE_SOLUTION_ARTICLES_IN_GROUP FS_SERVICE_BOT_SLACK_APPROVAL_OPEN_OTHER_DETAILS_MODAL FS_SERVICE_BOT_SLACK_APPROVAL_OTHER_DETAILS_NEXT
                      FS_SERVICE_BOT_SLACK_APPROVAL_OTHER_DETAILS_PREV)

  SLACK_INTENT_TYPES = [:solution_articles, :service_items, :static_actions, :smalltalk, :unknown, :gibberish, :hybrid]
  SLACK_INTENT_EVENT_TYPES = [:app_mention, :message_received]
  MSTEAMS_ACTION_IDS = [:FS_SERVICE_BOT_MSTEAMS_OPEN_APPROVAL_STATUS_FORM_IN_DM, :FS_SERVICE_BOT_MSTEAMS_OPEN_APPROVAL_FORM_IN_DM,
                        :FS_SERVICE_BOT_MSTEAMS_APPROVAL_REJECT_IN_DM, :FS_SERVICE_BOT_MSTEAMS_APPROVAL_APPROVE_IN_DM,
                        :FS_SERVICE_BOT_MSTEAMS_ADD_REPLY_OR_NOTE_IN_DM, :FS_SERVICE_BOT_MSTEAMS_OPEN_CONVERSATION_FORM_IN_DM,
                        :FS_SERVICE_BOT_TEAMS_OCS_TICKET_PRIVATE_NOTE_IN_DM, :FS_SERVICE_BOT_MSTEAMS_SEARCH_SERVICE_ITEMS_IN_GROUP,
                        :FS_SERVICE_BOT_MSTEAMS_MORE_SERVICE_ITEMS_IN_GROUP, :FS_SERVICE_BOT_MSTEAMS_SEARCH_SOLUTION_ARTICLES_IN_GROUP,
                        :FS_SERVICE_BOT_MSTEAMS_MORE_SOLUTION_ARTICLES_IN_GROUP, :FS_SERVICE_BOT_MSTEAMS_FETCH_TICKET_IN_GROUP,
                        :FS_SERVICE_BOT_MSTEAMS_ASSOCIATE_GROUP_CHANNEL, :FS_SERVICE_BOT_MSTEAMS_OPEN_CONVERSATION_FORM_IN_GROUP,
                        :FS_SERVICE_BOT_MSTEAMS_OPEN_UPDATE_TICKET_FORM_IN_GROUP, :FS_SERVICE_BOT_MSTEAMS_UPDATE_TICKET_IN_GROUP,
                        :FS_SERVICE_BOT_MSTEAMS_FETCH_GROUP_TICKETS, :FS_SERVICE_BOT_MSTEAMS_PLACE_SERVICE_REQUEST_IN_GROUP,
                        :FS_SERVICE_BOT_MSTEAMS_OPEN_REQUESTED_ITEMS_FORM_CONTINUE_IN_GROUP, :FS_SERVICE_BOT_MSTEAMS_REQUESTED_ITEM_FORM_SUBMIT_IN_GROUP,
                        :FS_SERVICE_BOT_MSTEAMS_OPEN_INCIDENT_FORM_IN_GROUP, :FS_SERVICE_BOT_MSTEAMS_RAISE_A_TICKET_IN_GROUP,
                        :FS_SERVICE_BOT_MSTEAMS_SEARCH_SERVICE_ITEMS_IN_DM, :FS_SERVICE_BOT_MSTEAMS_MORE_SERVICE_ITEMS_IN_DM,
                        :FS_SERVICE_BOT_MSTEAMS_SEARCH_SOLUTION_ARTICLES_IN_DM, :FS_SERVICE_BOT_MSTEAMS_MORE_SOLUTION_ARTICLES_IN_DM,
                        :FS_SERVICE_BOT_MSTEAMS_FETCH_APPROVAL, :FS_SERVICE_BOT_MSTEAMS_REQUESTER_FILTER_TICKETS, :FS_SERVICE_BOT_MSTEAMS_AGENT_FILTER_TICKETS,
                        :FS_SERVICE_BOT_MSTEAMS_AGENT_SHOW_REQUESTED_TICKETS_IN_DM, :FS_SERVICE_BOT_MSTEAMS_AGENT_SHOW_ASSIGNED_TICKETS_IN_DM,
                        :FS_SERVICE_BOT_MSTEAMS_FETCH_TICKET_IN_DM, :FS_SERVICE_BOT_MSTEAMS_PLACE_SERVICE_REQUEST_IN_DM,
                        :FS_SERVICE_BOT_MSTEAMS_OPEN_REQUESTED_ITEMS_FORM_CONTINUE_IN_DM, :FS_SERVICE_BOT_MSTEAMS_REQUESTED_ITEM_FORM_SUBMIT_IN_DM,
                        :FS_SERVICE_BOT_MSTEAMS_OPEN_INCIDENT_FORM_IN_DM, :FS_SERVICE_BOT_MSTEAMS_RAISE_A_TICKET_IN_DM, :FS_SERVICE_BOT_MSTEAMS_OPEN_INCIDENT_FORM_CONTINUE_IN_DM, :FS_SERVICE_BOT_MSTEAMS_OPEN_INCIDENT_FORM_CONTINUE_IN_GROUP, :FS_SERVICE_BOT_MSTEAMS_ADD_REPLY_OR_NOTE_IN_GROUP
  ]
  MSTEAMS_INTERACTIVE_ACTION_IDS = [:search_service_item, :search_solution_article, :more_service_items, :more_solution_articles]
  MSTEAMS_TASK_ACTIONS = [:open_ticket_form, :construct_sr_info, :construct_sr_form, :place_sr_order, :construct_incident_info, :raise_incident]
  MSTEAMS_INTENT_TYPES = [:solution_articles, :service_items, :static_actions, :smalltalk, :unknown, :gibberish, :hybrid, :loading,
                          :solution_articles_multiturn, :service_request_multiturn, :create_service_request_partial_form,
                          :review_service_request, :create_service_request, :create_service_request_edited, :create_service_request_complex_form]
  GROUP_COMMANDS = %w[associate dissociate reassociate fetch_group_tickets fetch_tickets]

  GEN_AI_FEATURES = %w[response_suggester ticket_summary ticket_resolution_notes article_generator writing_assistant conversation_summary email_bot]

  SUPPORT_PORTAL_INTENT_TYPES = [:solution_articles, :solution_articles_multiturn, :smalltalk, :unknown, :service_items, :create_service_request, :service_request_multiturn, :create_service_request_partial_form, :create_service_request_complex_form, :review_service_request, :loading, :static_actions, :FS_SERVICE_BOT_SUPPORT_PORTAL_APPROVAL_APPROVE, :FS_SERVICE_BOT_SUPPORT_PORTAL_APPROVAL_REJECT, :FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_SUPPORT_PORTAL_YES, :FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_SUPPORT_PORTAL_NO, :FS_SERVICE_BOT_SUPPORT_PORTAL_SEARCH, :FS_SERVICE_BOT_SUPPORT_PORTAL_PLACE_SERVICE_REQUEST, :FS_SERVICE_BOT_SUPPORT_PORTAL_EDIT_SERVICE_REQUEST, :FS_SERVICE_BOT_SUPPORT_PORTAL_RAISE_A_TICKET, :FS_SERVICE_BOT_SUPPORT_PORTAL_ALL_TICKETS, :FS_SERVICE_BOT_SUPPORT_PORTAL_ALL_APPROVALS]

  def slack_reply_home
    { body: 'hello', version: 'channel', id: 107 }
  end

  def slack_default_message
    { body: 'hi', version: 'channel', id: 107 }
  end

  def slack_note_home
    { notify_emails: ['sample@freshservice.com'], private: true, body: 'hello', version: 'channel', id: '1' }
  end

  def slack_reply
    { action_block: { scope: 'DM', payload: { view: { state: { values: { 'reply': { 'payload': { 'value': 'reply_body' } } } } } } } }.with_indifferent_access
  end

  def slack_note
    { action_block: { scope: 'DM', payload: { view: { state: { values: { 'private_note': { 'paylaod': { 'value': 'private_note_body' } } } } } } } }.with_indifferent_access
  end

  def slack_approvals
    { approval_status: 1, remark: 'approved', version: 'channel', id: '1' }
  end

  def slack_mention(event: 'APP_MENTION')
    { event: event, channel_type: 'SLACK', version: 'channel', id: 'slack', metadata: { source: 'dm' } }
  end

  def slack_app_mention
    { event: 'APP_MENTION', channel_type: 'SLACK', version: 'channel', id: 'slack' }
  end

  def workspace_app_disconnected
    { event: 'WORKSPACE_APP_DISCONNECTED', channel_type: 'MS_TEAMS' }
  end

  def slack_ticket_update
    { description: 'Details about the issue...', subject: 'Support Needed...', status: 2 }
  end

  def slack_experience_req(action_id, scope)
    { "app_users" => [{ "role" => 1, "user_id" => 7839866231327279832, "profile" => { "is_oauth_done" => 1, "timezone" => "Asia/Kolkata", "bot" => false, "profile_id" => 7839866231327279473, "name" => "sample", "is_bot" => false, "profile_unique_id" => "sample@freshworks.com", "external_user_id" => "U04BBFBNMFC" }, "external_user_id" => "7839866231327279832" }], "app_provider" => { "provider_unique_id" => "A01JPL1QGSK", "latest_version" => { "scope" => "channels:history,channels:read,channels:manage,chat:write,commands,groups:history,groups:read,groups:write,links:read,links:write,mpim:read,mpim:history,users:read,users:read.email,im:history,app_mentions:read", "user_scope" => "channels:read,channels:write,chat:write,groups:read,groups:write", "version" => "2" }, "client_id" => "[FILTERED]" }, "client" => { "channel_unique_id" => "T04AD5HNVFW", "account_id" => 940000002, "account_domain" => "sravan.freshttl.com", "account_cname" => "", "app_version" => "2", "org_id" => 460350611790661229, "name" => "RC_Slack_Stagging", "owner_application_id" => 3, "application_id" => 15, "channel_id" => 7839866231326600691 }, "action_block" => { "payload_type" => "block_actions", "payload" => { "container" => { "ephemeral" => false, "attachmentId" => nil, "text" => nil, "type" => "message", "messageTs" => "1678073652.898819", "app_unfurl" => false, "channelId" => "D04C16KM056" }, "apiAppId" => "A01JPL1QGSK", "enterprise" => nil, "triggerId" => "4913164298609.4353187777540.b99079f3a9478e5cc6adb5939e1873d3", "channel" => { "name" => "directmessage", "id" => "D04C16KM056" }, "team" => { "domain" => "rcslackstagging", "id" => "T04AD5HNVFW", "enterpriseId" => nil, "enterpriseName" => nil }, "type" => "block_actions", "message" => { "itemType" => nil, "attachments" => nil, "unfurlLinks" => false, "replyUsersCount" => nil, "hidden" => false, "upload" => false, "purpose" => nil, "channel" => nil, "replyUsers" => nil, "type" => "message", "displayAsBot" => false, "lastRead" => nil, "subscribed" => false, "file" => nil, "starred" => false, "subtype" => nil, "clientMsgId" => nil, "threadBroadcast" => false, "intro" => false, "pinnedTo" => nil, "root" => nil, "latestReply" => nil, "inviter" => nil, "text" => "No relevant result(s) found. Would you like to try below options?", "botId" => "B04APAYBL01", "locked" => false, "wibblr" => false, "unfurlMedia" => false, "item" => nil, "edited" => nil, "blocks" => [{ "blockId" => "gYK6", "text" => { "text" => "No relevant result(s) found. Would you like to try below options?", "type" => "mrkdwn", "verbatim" => false }, "type" => "section", "fields" => nil, "accessory" => nil }, { "blockId" => "+ka", "elements" => [{ "confirm" => nil, "actionId" => "FS_SERVICE_BOT_SEARCH_SERVICE_ITEMS_IN_DM", "style" => nil, "text" => { "emoji" => true, "text" => "Search service items", "type" => "plain_text" }, "type" => "button", "value" => "{\"group_id\":null,\"parent_thread_id\":null,\"trace_id\":\"16f8845a-fc99-4def-a9f2-a9c1c9925532\",\"query_text\":\"Servicebot Staging vpn issues\",\"is_helpful\":false,\"conversation_id\":\"ced6e29a-9010-48c5-83bc-621328650e12\"}", "url" => nil }, { "confirm" => nil, "actionId" => "hCwf", "style" => nil, "text" => { "emoji" => true, "text" => "Search on portal :arrow_upper_right:", "type" => "plain_text" }, "type" => "button", "value" => nil, "url" => "https://sample@freshservice.com/support/search?feedback_property=solutions&term=Servicebot+Staging+vpn+issues&trace_id=16f8845a-fc99-4def-a9f2-a9c1c9925532" }, { "confirm" => nil, "actionId" => "FS_SERVICE_BOT_RAISE_A_TICKET_IN_DM", "style" => nil, "text" => { "emoji" => true, "text" => "Raise a Ticket", "type" => "plain_text" }, "type" => "button", "value" => "{\"action_id\":\"FS_SERVICE_BOT_RAISE_A_TICKET_IN_DM\",\"group_id\":null,\"parent_thread_id\":null,\"trace_id\":\"16f8845a-fc99-4def-a9f2-a9c1c9925532\",\"query_text\":\"Servicebot Staging vpn issues\",\"is_helpful\":false,\"ask_feedback\":null}", "url" => nil }], "type" => "actions" }], "parentUserId" => nil, "team" => "T04AD5HNVFW", "xfiles" => nil, "icons" => nil, "botLink" => nil, "replyCount" => nil, "replies" => nil, "files" => nil, "topic" => nil, "reactions" => nil, "botProfile" => nil, "comment" => nil, "threadTs" => nil, "user" => "U049W5Q5P2T", "username" => nil, "ts" => "1678073652.898819" }, "token" => "dummy", "responseUrl" => "https://hooks.slack.com/actions/T04AD5HNVFW/4924215657856/dVHMCtzXq62gXcqU9ftXMkGl", "view" => nil, "enterpriseInstall" => false, "state" => { "values" => {} }, "user" => { "teamId" => "T04AD5HNVFW", "name" => "sravan.kumar", "id" => "U04BBFBNMFC", "username" => "sravan.kumar" }, "actions" => [{ "initialOption" => nil, "initialConversations" => nil, "selectedChannel" => nil, "type" => "button", "selectedDate" => nil, "selectedConversations" => nil, "initialChannel" => nil, "selectedConversation" => nil, "selectedOptions" => nil, "text" => { "emoji" => true, "text" => "Raise a Ticket", "type" => "plain_text" }, "placeholder" => nil, "value" => "{\"action_id\":\"#{action_id}\",\"group_id\":null,\"parent_thread_id\":null,\"trace_id\":\"16f8845a-fc99-4def-a9f2-a9c1c9925532\",\"query_text\":\"Servicebot Staging vpn issues\",\"is_helpful\":false,\"ask_feedback\":null}", "actionTs" => "1678083815.950389", "selectedTime" => nil, "minQueryLength" => nil, "selectedUsers" => nil, "initialConversation" => nil, "selectedChannels" => nil, "selectedUser" => nil, "initialUser" => nil, "selectedOption" => nil, "url" => nil, "initialDate" => nil, "initialUsers" => nil, "blockId" => "+ka", "confirm" => nil, "initialTime" => nil, "initialChannels" => nil, "initialOptions" => nil, "actionId" => action_id }] }, "action_id" => action_id, "scope" => scope }, "channel_type" => "SLACK", "request_id" => "9e0c7a25-c1bc-45a0-8b2d-c90c666c1fa8", "version" => "channel", "id" => "slack" }.with_indifferent_access
  end

  def slack_intent_req(event_type: 'message_received', intent_type: 'static_actions')
    { "product" => "freshservice", "advice_callback_url" => "https://sample@freshervice.com/answer_bot/freddy/slack/intent", "account_id" => "1", "group_id" => "4", "query_text" => "hi", "query_text_locale" => "en", "intent_preferences" => { "smalltalk_enabled" => true, "nlu_enabled" => true, "solution_articles_enabled" => true, "solution_articles_include_private" => true, "solution_articles_size" => 10, "service_items_enabled" => true, "service_items_include_private" => true, "service_items_size" => 10, "static_actions_enabled" => true, "static_action_classes" => %w("fservice_agent_actions" "fservice_requester_actions"), "canned_responses_enabled" => false, "canned_responses_size" => nil, "include_solution_article_description" => true, "include_service_item_description" => true, "hybrid_response_enabled" => true, "hybrid_response_size" => 10 }, "conversation_id" => "30088841-74a0-446c-980a-8e2589840be1", "message_id" => "1678091260.779629", "channel_type" => "chat", "channel_product" => "slack", "channel_context" => { "user_email" => "sravan.kumar@freshworks.com", "account_id" => 940000002, "request_id" => "37a8280a-879f-41f4-a82a-a8c1b73d517f", "portal_id" => 4, "fs_request_id" => "ef5bb74f-e74a-41ec-8605-3e4f57742c74", "user_id" => 30, "event_type" => "message_received", "scope" => "DM", "channel_type" => "SLACK", "channel_id" => 7839866231326600691, "intent_preferences" => { "solution_articles_enabled" => true, "service_items_enabled" => true } }, "responses" => [{ "message_id" => "8a79f7a4-9d33-4f66-9319-8ba00403fcec", "trace_id" => "a2137fa7-5878-4d3a-83f9-1baa47eb33ab", "intent_type" => "static_actions", "intent_meta" => { "action_class" => "fservice_requester_actions", "action" => "greeting_with_educate_user" }, "keyword_query" => "hi", "nlu_intent" => "static_actions" }], "id" => "slack", "intent" => { "product" => "freshservice", "advice_callback_url" => "https://sample@freshservice.com/answer_bot/freddy/slack/intent", "account_id" => "940000002", "group_id" => "4", "query_text" => "hi", "query_text_locale" => "en", "intent_preferences" => { "smalltalk_enabled" => true, "nlu_enabled" => true, "solution_articles_enabled" => true, "solution_articles_include_private" => true, "solution_articles_size" => 10, "service_items_enabled" => true, "service_items_include_private" => true, "service_items_size" => 10, "static_actions_enabled" => true, "static_action_classes" => %w("fservice_agent_actions", "fservice_requester_actions"), "canned_responses_enabled" => false, "canned_responses_size" => nil, "include_solution_article_description" => true, "include_service_item_description" => true, "hybrid_response_enabled" => true, "hybrid_response_size" => 10 }, "conversation_id" => "30088841-74a0-446c-980a-8e2589840be1", "message_id" => "1678091260.779629", "channel_type" => "chat", "channel_product" => "slack", "channel_context" => { "user_email" => "sravan.kumar@freshworks.com", "account_id" => 940000002, "request_id" => "37a8280a-879f-41f4-a82a-a8c1b73d517f", "portal_id" => 4, "fs_request_id" => "ef5bb74f-e74a-41ec-8605-3e4f57742c74", "user_id" => 30, "event_type" => event_type, "scope" => "DM", "channel_type" => "SLACK", "channel_id" => 7839866231326600691, "intent_preferences" => { "solution_articles_enabled" => true, "service_items_enabled" => true } }, "responses" => [{ "message_id" => "8a79f7a4-9d33-4f66-9319-8ba00403fcec", "trace_id" => "a2137fa7-5878-4d3a-83f9-1baa47eb33ab", "intent_type" => intent_type, "intent_meta" => { "action_class" => "fservice_requester_actions", "action" => "greeting_with_educate_user" }, "keyword_query" => "hi", "nlu_intent" => intent_type }] } }.with_indifferent_access
  end

  def support_portal_intent_req(intent_type)
    { "product" => "freshservice", "advice_callback_url" => "https://sample.freshttl.com/answer_bot/freddy/intent", "account_id" => "1", "group_id" => "4", "query_text" => "vpn issues", "query_text_locale" => "en", "intent_preferences" => { "smalltalk_enabled" => false, "nlu_enabled" => true, "solution_articles_enabled" => false, "solution_articles_include_private" => true, "solution_articles_size" => 10, "service_items_enabled" => true, "service_items_include_private" => true, "service_items_size" => 10, "static_actions_enabled" => false, "static_action_classes" => ["fservice_requester_actions"], "canned_responses_enabled" => false, "canned_responses_size" => nil, "include_solution_article_description" => true, "include_service_item_description" => true, "hybrid_response_enabled" => false, "hybrid_response_size" => 10 }, "conversation_id" => "7839866231326586091", "message_id" => "c71397b2-f6c8-4db3-b019-9bc045a8b255", "channel_type" => "chat", "channel_product" => "support-portal", "channel_context" => { "scope" => 'dm', "user_email" => "sample@5rtlmc.onmicrosoft.com", "account_id" => 1, "request_id" => nil, "portal_id" => 4, "fs_request_id" => "a4a474f7-470f-9e77-9a81-56fb9302ba68", "user_id" => 118, "channel_params" => { "appUser" => { "role" => 1, "externalUserId" => "7839866231327276468", "profile" => { "profileUniqueId" => "sample@5rtlmc.onmicrosoft.com", "name" => "FNU LNU" } }, "metadata" => { "requestTag" => "c2f6ac83-c460-4a07-b6fb-d008f4fb06da" }, "requestId" => "c2f6ac83-c460-4a07-b6fb-d008f4fb06da", "conversationId" => 7839866231326586091, "client" => { "accountId" => "1", "accountDomain" => "sample.freshttl.com", "channelUniqueId" => "abe92291-f109-4e88-9d54-2259bb87bd6c", "applicationId" => "3", "channelId" => "7839866231326600314", "orgId" => "460350611790661229" }, "channelType" => "support-portal", "event" => "MESSAGE_RECEIVED", "receivedAt" => 1678098854521, "subdomain" => "channel-us", "format" => "json", "controller" => "answer_bot/channel", "action" => "message" }, "intent_preferences" => { "solution_articles_enabled" => false, "service_items_enabled" => true } }, "responses" => [{ "message_id" => "d09dc873-03c5-41fb-ae5e-2993f62e5cd0", "trace_id" => "572925bd-5edc-46a0-ab77-04d3ff61cc4a", "intent_type" => intent_type, "intent_meta" => {}, "keyword_query" => "vpn" }] }.with_indifferent_access
  end

  def msteams_params(additional_params)
    { handle_error: 'new_card', replyToId: '1640253150483', ticket_id: 1 }.merge!(additional_params).with_indifferent_access
  end

  def msteams_experience_req(action_id, scope)
    {
      "event": "INTERACTION",
      "app_users": [
        {
          "profile": {
            "profile_unique_id": "sample@5rtlmc.onmicrosoft.com",
            "timezone": "Asia/Calcutta",
            "external_user_id": "ac589211-71be-4633-b5b8-f9cdd938d057"
          },
          "user_id": "7839866231327335182"
        }
      ],
      "client": {
        "account_id": 940000002,
        "channel_id": "7839866231326609364",
        "organisation_id": "460350611790661229"
      },
      "channel_type": "MS_TEAMS",
      "action_block": {
        "payload_type": "task/fetch",
        "scope": scope,
        "action_id": "invoke",
        "payload": {
          "name": "task/fetch",
          "type": "invoke",
          "timestamp": "2023-09-11T10:06:06.659Z",
          "localTimestamp": "2023-09-11T10:06:06.659Z",
          "id": "f:e4e3e8b7-f379-e896-53b7-b9648db40020",
          "channelId": "msteams",
          "serviceUrl": "https://smba.trafficmanager.net/amer/",
          "from": {
            "id": "29:1fBMtfded1BEQOhPid_Il7qS-qWC4boSzdDWJwn7ABzdWfx1ekZVoMGzjbk9l3twYfy7gUoV88lM-wGsFM_DOFA",
            "name": "sample",
            "aadObjectId": "ac589211-71be-4633-b5b8-f9cdd938d057"
          },
          "conversation": {
            "isGroup": true,
            "conversationType": "channel",
            "tenantId": "abe92291-f109-4e88-9d54-2259bb87bd6c",
            "id": "19:ucGMaEgUmN-IxiYg61GrGoe0c3Zy_pkf3zg1dE0g9bY1@thread.tacv2;messageid=1694424485568"
          },
          "recipient": {
            "id": "125",
            "name": "Freshttl Bot"
          },
          "entities": [
            {
              "locale": "en-US",
              "country": "US",
              "platform": "Mac",
              "timezone": "Asia/Calcutta",
              "type": "clientInfo"
            }
          ],
          "channelData": {
            "channel": {
              "id": "19:ucGMaEgUmN-IxiYg61GrGoe0c3Zy_pkf3zg1dE0g9bY1@thread.tacv2"
            },
            "team": {
              "id": "19:ucGMaEgUmN-IxiYg61GrGoe0c3Zy_pkf3zg1dE0g9bY1@thread.tacv2"
            },
            "tenant": {
              "id": "abe92291-f109-4e88-9d54-2259bb87bd6c"
            },
            "source": {
              "name": "compose"
            },
            "legacy": {
              "replyToId": "1:1Ou3q-bBvH_OdbrlrlCGIfKenXEQrvBxmkGPv2KuO3Cw"
            }
          },
          "replyToId": "1694424485568",
          "value": {
            "data": {
              "action_id": action_id,
              "ticket_id": 1947,
              "type": "task/fetch"
            },
            "context": {
              "theme": "default"
            }
          },
          "locale": "en-US",
          "localTimezone": "Asia/Calcutta",
          "product": "FRESHSERVICE",
          "isAction": true,
          "rawTimestamp": "2023-09-11T10:06:06.659Z",
          "rawLocalTimestamp": "2023-09-11T15:36:06.659+05:30",
          "callerId": "urn:botframework:azure"
        },
        "group_id": "7839866231326716875",
        "group_parent_id": "5084"
      },
      "received_at": 1694426766976,
      "request_id": "d2eb02b0-508a-11ee-9af9-8df2d98b0613",
      "version": "channel",
      "id": "msteams"
    }
  end

  def msteams_task_action(action_id)
    { "trace_id" => "5e3e6b22-b331-42fc-bd2e-053a52f2e6ab", "account_id" => 1, "is_helpful" => false, "query_text" => "vpn issues", "task_action" => action_id, "type" => "task/fetch", "teamsPayload" => { "trace_id" => "5e3e6b22-b331-42fc-bd2e-053a52f2e6ab", "account_id" => 940000002, "is_helpful" => false, "query_text" => "vpn issues", "task_action" => action_id, "type" => "task/fetch" }, "meta" => { "emailId" => "sravanfreshttl@5rtlmc.onmicrosoft.com", "accountId" => 1 }, "emailId" => "sample@5rtlmc.onmicrosoft.com", "event" => "TASKS", "subdomain" => "channel-us" }
  end

  def msteams_interactive_action(freddy_ui_action)
    { "appUser" => { "role" => 1, "externalUserId" => "7839866231327276468", "profile" => { "profileUniqueId" => "sample@5rtlmc.onmicrosoft.com", "name" => "FNU LNU" } }, "metadata" => { "requestTag" => "599823cd-00f3-4abd-8d52-3855677a7923" }, "requestId" => "599823cd-00f3-4abd-8d52-3855677a7923", "conversationId" => 7839866231326586091, "client" => { "accountId" => "1", "accountDomain" => "sample.freshservice.com", "channelUniqueId" => "abe92291-f109-4e88-9d54-2259bb87bd6c", "applicationId" => "3", "channelId" => "7839866231326600314", "orgId" => "460350611790661229" }, "channelType" => "MS_TEAMS", "event" => "MESSAGE_RECEIVED", "message" => { "content" => { "payLoad" => { "freddy_ui_action" => freddy_ui_action, "trace_id" => "1485c124-16d4-4a22-9213-23da63ff5a95", "account_id" => 1, "is_helpful" => false, "replyToId" => "1677758680727", "query_text" => "vpn issues" }, "type" => "INTERACTIVE" } }, "receivedAt" => 1677758689554, "subdomain" => "channel-us", "format" => :json, "controller" => "answer_bot/channel", "action" => "message" }
  end

  def msteams_intent_req(intent_type)
    { "product" => "freshservice", "advice_callback_url" => "https://sample.freshttl.com/answer_bot/freddy/intent", "account_id" => "1", "group_id" => "4", "query_text" => "vpn issues", "query_text_locale" => "en", "intent_preferences" => { "smalltalk_enabled" => false, "nlu_enabled" => true, "solution_articles_enabled" => false, "solution_articles_include_private" => true, "solution_articles_size" => 10, "service_items_enabled" => true, "service_items_include_private" => true, "service_items_size" => 10, "static_actions_enabled" => false, "static_action_classes" => ["fservice_requester_actions"], "canned_responses_enabled" => false, "canned_responses_size" => nil, "include_solution_article_description" => true, "include_service_item_description" => true, "hybrid_response_enabled" => false, "hybrid_response_size" => 10 }, "conversation_id" => "7839866231326586091", "message_id" => "c71397b2-f6c8-4db3-b019-9bc045a8b255", "channel_type" => "chat", "channel_product" => "ms_teams", "channel_context" => { "scope" => 'DM', "user_email" => "sample@5rtlmc.onmicrosoft.com", "account_id" => 1, "request_id" => nil, "portal_id" => 4, "fs_request_id" => "a4a474f7-470f-9e77-9a81-56fb9302ba68", "user_id" => 118, "channel_params" => { "appUser" => { "role" => 1, "externalUserId" => "7839866231327276468", "profile" => { "profileUniqueId" => "sample@5rtlmc.onmicrosoft.com", "name" => "FNU LNU" } }, "metadata" => { "requestTag" => "c2f6ac83-c460-4a07-b6fb-d008f4fb06da" }, "requestId" => "c2f6ac83-c460-4a07-b6fb-d008f4fb06da", "conversationId" => 7839866231326586091, "client" => { "accountId" => "1", "accountDomain" => "sample.freshttl.com", "channelUniqueId" => "abe92291-f109-4e88-9d54-2259bb87bd6c", "applicationId" => "3", "channelId" => "7839866231326600314", "orgId" => "460350611790661229" }, "channelType" => "MS_TEAMS", "event" => "MESSAGE_RECEIVED", "receivedAt" => 1678098854521, "subdomain" => "channel-us", "format" => "json", "controller" => "answer_bot/channel", "action" => "message" }, "intent_preferences" => { "solution_articles_enabled" => false, "service_items_enabled" => true } }, "responses" => [{ "message_id" => "d09dc873-03c5-41fb-ae5e-2993f62e5cd0", "trace_id" => "572925bd-5edc-46a0-ab77-04d3ff61cc4a", "intent_type" => intent_type, "intent_meta" => {}, "keyword_query" => "vpn" }] }.with_indifferent_access
  end

  def msteams_workspace_app_connected
    { "event" => 'WORKSPACE_APP_CONNECTED', "region" => 'US', "channel_type" => 'MSTEAMS', "client" => { "application_id" => 3, "account_id" => 1, 'channel_id' => 123, "owner_application_id" => 2, "org_id" => 11113, "channel_unique_id" => 'T010TRRQELV', "account_domain" => '', }, "request_id" => '8fc054e3-efb5-4213-b64d-22b44c849f90', "app_users" => [{ "user_id" => 1, "role" => 'Agent', "profile" => { "profile_id" => 1, "first_name" => 'sample', "last_name" => 'sample', "profile_unique_id" => '', "external_user_id" => 'String', "is_bot" => false, }, },], "received_at" => 1572525443278, }
  end

  def msteams_sr_approval
    { "is_markdown": true, "body": { "MS_TEAMS": { "type": "ADAPTIVE_CARD", "card_info": { "type": "AdaptiveCard", "body": [{ "type": "Container", "separator": true, "items": [{ "type": "TextBlock", "text": "**sravan** has submitted a request for your approval", "wrap": true, "horizontalAlignment": "Left", "separator": true, "spacing": "None", "color": "Dark" }], "style": "emphasis", "bleed": true }, { "type": "Container", "items": [{ "type": "Container", "spacing": "ExtraLarge", "separator": true, "style": "default", "items": [{ "type": "ColumnSet", "columns": [{ "type": "Column", "items": [{ "type": "TextBlock", "text": "[[#SR-1056]](https://sravan.freshttl.com/public/approvals/token?value=dummyCJhbGciOiJIUzI1NiJ9.WzI0NjksZmFsc2UsMTY3ODExMzIzNV0.XBMJr5AFXqaIhYtFvwuE1PyRsucQBTblMil2DxMqM6U)", "size": "Large", "weight": "Bolder", "wrap": true }, { "type": "TextBlock", "text": "Request for sample : iPad 11", "size": "Medium", "weight": "Bolder", "maxLines": 2 }], "verticalContentAlignment": "Center" }] }, { "type": "ColumnSet", "columns": [{ "type": "Column", "width": "stretch", "items": [{ "type": "TextBlock", "text": "Priority" }] }, { "type": "Column", "width": "stretch", "items": [{ "type": "TextBlock", "text": " **Medium**" }] }] }, { "type": "ColumnSet", "columns": [{ "type": "Column", "width": "stretch", "items": [{ "type": "TextBlock", "text": "Status" }] }, { "type": "Column", "width": "stretch", "items": [{ "type": "TextBlock", "text": "**Open**" }] }] }, { "type": "ColumnSet", "columns": [{ "type": "Column", "width": "stretch", "items": [{ "type": "TextBlock", "text": "Approval Requested By" }] }, { "type": "Column", "width": "stretch", "items": [{ "type": "TextBlock", "text": "**sravan dev**" }] }] }, { "type": "Container", "items": [{ "type": "ColumnSet", "columns": [{ "type": "Column", "width": "stretch", "items": [{ "type": "TextBlock", "text": "Request for" }] }, { "type": "Column", "width": "stretch", "items": [{ "type": "TextBlock", "text": "**sample**" }] }] }, { "type": "ColumnSet", "columns": [{ "type": "Column", "width": "stretch", "items": [{ "type": "TextBlock", "text": "Total Cost" }] }, { "type": "Column", "width": "stretch", "items": [{ "type": "TextBlock", "text": "**$ 20.00**" }] }] }, { "type": "Container", "style": "emphasis", "bleed": true, "items": [{ "type": "ColumnSet", "columns": [{ "type": "Column", "items": [{ "type": "TextBlock", "text": "**Requested item(s)**" }], "width": 50 }, { "type": "Column", "spacing": "Large", "items": [{ "type": "TextBlock", "text": "**Quantity**", "horizontalAlignment": "Left" }], "width": 15 }, { "type": "Column", "items": [{ "type": "TextBlock", "text": "**Price**", "horizontalAlignment": "Left" }], "width": 15 }, { "type": "Column", "id": "req_items_down", "spacing": "Small", "verticalContentAlignment": "Center", "items": [], "width": "auto" }, { "type": "Column", "id": "req_items_up", "isVisible": false, "spacing": "Small", "verticalContentAlignment": "Center", "items": [], "width": "auto" }] }] }, { "type": "Container", "id": "requested_items", "items": [{ "type": "Container", "items": [{ "type": "ColumnSet", "columns": [{ "type": "Column", "items": [{ "type": "TextBlock", "text": " iPad 11" }], "width": 50 }, { "type": "Column", "spacing": "Large", "items": [{ "type": "TextBlock", "text": "--", "horizontalAlignment": "Left" }], "width": 15 }, { "type": "Column", "items": [{ "type": "TextBlock", "text": "--", "horizontalAlignment": "Left" }], "width": 15 }, { "type": "Column", "items": [{ "type": "TextBlock", "text": "", "horizontalAlignment": "Center" }], "width": "20px" }] }, { "type": "ColumnSet", "columns": [{ "type": "Column", "items": [{ "type": "TextBlock", "text": "01 The standard Lorem Ipsum \"\"\"passage, used since the 1500s \"Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod tempor incididunt ut labore et dolore magna aliqua. Ut enim ad minim veniam, quis nostrud exercitation ullamco laboris ni" }], "width": 50 }, { "type": "Column", "spacing": "Large", "items": [{ "type": "TextBlock", "text": "1", "horizontalAlignment": "Left" }], "width": 15 }, { "type": "Column", "items": [{ "type": "TextBlock", "text": "$ 10.00", "horizontalAlignment": "Left" }], "width": 15 }, { "type": "Column", "items": [{ "type": "TextBlock", "text": "", "horizontalAlignment": "Center" }], "width": "20px" }] }, { "type": "ColumnSet", "columns": [{ "type": "Column", "items": [{ "type": "TextBlock", "text": "03" }], "width": 50 }, { "type": "Column", "spacing": "Large", "items": [{ "type": "TextBlock", "text": "1", "horizontalAlignment": "Left" }], "width": 15 }, { "type": "Column", "items": [{ "type": "TextBlock", "text": "$ 10.00", "horizontalAlignment": "Left" }], "width": 15 }, { "type": "Column", "items": [{ "type": "TextBlock", "text": "", "horizontalAlignment": "Center" }], "width": "20px" }] }, { "type": "ColumnSet", "columns": [{ "type": "Column", "items": [{ "type": "TextBlock", "text": "0" }], "width": 50 }, { "type": "Column", "spacing": "Large", "items": [{ "type": "TextBlock", "text": "--", "horizontalAlignment": "Left" }], "width": 15 }, { "type": "Column", "items": [{ "type": "TextBlock", "text": "--", "horizontalAlignment": "Left" }], "width": 15 }, { "type": "Column", "items": [{ "type": "TextBlock", "text": "", "horizontalAlignment": "Center" }], "width": "20px" }] }] }], "isVisible": false }] }] }] }, { "type": "Container", "items": [{ "type": "ActionSet", "actions": [{ "type": "Action.Submit", "title": "Approve", "data": { "msteams": { "type": "task/fetch" }, "action_id": "FS_SERVICE_BOT_MSTEAMS_OPEN_APPROVAL_FORM_IN_DM", "ticket_id": 1056, "approval_id": 2469, "approval_action": "approval_approve", "approvable_type": "Helpdesk::Ticket" } }, { "type": "Action.Submit", "title": "Reject", "data": { "msteams": { "type": "task/fetch" }, "action_id": "FS_SERVICE_BOT_MSTEAMS_OPEN_APPROVAL_FORM_IN_DM", "ticket_id": 1056, "approval_id": 2469, "approval_action": "approval_reject", "approvable_type": "Helpdesk::Ticket" } }, { "type": "Action.Submit", "title": "Reply to ticket", "data": { "msteams": { "type": "task/fetch" }, "action_id": "FS_SERVICE_BOT_MSTEAMS_OPEN_CONVERSATION_FORM_IN_DM", "ticket_id": 1056, "approval_id": 2469, "approvable_type": "Helpdesk::Ticket" } }, { "type": "Action.Submit", "title": "Approval status", "data": { "msteams": { "type": "task/fetch" }, "action_id": "FS_SERVICE_BOT_MSTEAMS_OPEN_APPROVAL_STATUS_FORM_IN_DM", "ticket_id": 1056, "approval_id": 2469, "approvable_type": "Helpdesk::Ticket" } }] }] }], "$schema": "http://adaptivecards.io/schemas/adaptive-card.json", "version": "1.2", "msteams": { "width": "Full" } } } }, "realm": "ms_teams", "user_email": "sample@5rtlmc.onmicrosoft.com", "act_as": "bot" }
  end

  def user_app_connected
    { event: 'WORKSPACE_APP_DISCONNECTED', channel_type: 'MS_TEAMS' }
  end

  def user_app_disconnected
    { event: 'WORKSPACE_APP_DISCONNECTED', channel_type: 'MS_TEAMS' }
  end

  def notification_worker_payload
    { config_name: :ticket_status_or_priority_changed, object_id: 291, channel_type: :msteams, options: { event_performer: "Sample", properties: { status: [2, 4], priority: nil }, doer_id: 7, model_changes: { status: [2, 4] } } }
  end

  def message_controller_payload(action_type)
    {
      "metadata": {
        "request_tag": "7e00b661-7bfb-4a61-adb7-1843603db53b"
      },
      "app_users": [
        {
          "role": 2,
          "user_id": 7839866231327335000,
          "profile": {
            "is_oauth_done": 0,
            "bot": false,
            "profile_id": 7839866231327334000,
            "name": "sample",
            "is_bot": false,
            "profile_unique_id": "sample@5rtlmc.onmicrosoft.com",
            "external_user_id": "ac589211-71be-4633-b5b8-f9cdd938d057"
          },
          "external_user_id": "7839866231327335182"
        }
      ],
      "app_user_ids": [
        7839866231327335000
      ],
      "message": {
        "values": {},
        "content": {
          "text": "<at>ServiceBot (Freshttl)</at> #{action_type}",
          "type": "TEXT"
        }
      },
      "version": "channel",
      "channel_message_id": "1694682117652",
      "ext_conversation_id": "19:016fb132824343f8a6cea127de0ad803@thread.tacv2",
      "channel_thread_id": "1694682117652",
      "group_parent_id": 5086,
      "group_id": 7839866231326717000,
      "received_at": 1694682118444,
      "client": {
        "channel_unique_id": "abe92291-f109-4e88-9d54-2259bb87bd6c",
        "account_id": 940000002,
        "account_domain": "acmecorp.freshttl.com",
        "app_version": "3",
        "org_id": 460350611790661250,
        "owner_application_id": 3,
        "application_id": 3,
        "channel_id": 7839866231326609000
      },
      "event": "MESSAGE_RECEIVED",
      "region": "freshttl.com",
      "channel_type": "MS_TEAMS",
      "bundle": {
        "type": "None"
      },
      "request_id": "7e00b661-7bfb-4a61-adb7-1843603db53b"
    }
  end

  context 'Virtual agent loggers added for slack and MS-teams actions' do
    it 'should add logger data for slack reply through home tab' do
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:ticket_reply,src:slack,body:hello,scope:hm/notify,evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: 'ticket_reply', params: slack_reply_home).call
    end

    it 'adds logger data for slack ticket note through home tab' do
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:ticket_note,src:slack,scope:hm/notify,evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: 'ticket_note', params: slack_note_home).call
    end

    it 'adds logger data for slack welcome message event' do
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:welcome_message,src:slack,scope:hm/notify,evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: 'welcome_message', params: slack_default_message).call
    end
    it 'adds logger data for slack ticket confirmation event' do
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:ticket_confirmation,src:slack,scope:hm/notify,evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: 'ticket_confirmation', params: slack_default_message).call
    end

    it 'adds logger data for slack ticket status_change event' do
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:ticket_status_change,src:slack,scope:hm/notify,evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: 'ticket_status_change', params: slack_default_message).call
    end

    it 'adds logger data for slack sr approval event' do
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:sr_approval,src:slack,scope:hm/notify,evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: 'sr_approval', params: slack_default_message).call
    end

    it 'adds logger data for slack change approval event' do
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:change_approval,src:slack,scope:hm/notify,evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: 'change_approval', params: slack_default_message).call
    end

    it 'should add logger data for slack notes through home tab' do
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:add_private_note,src:slack,body:hello,pvt:true,scope:hm/notify,evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: 'add_private_note', params: slack_note_home).call
    end

    it 'should add logger data for slack approvals through home tab' do
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:approval_approve,src:slack,body:approved,status:1,scope:hm/notify,evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: 'approval_approve', params: slack_approvals).call
    end

    it 'should add logger data for slack ticket update through home tab' do
      @agent.make_current
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:update_ticket,src:slack,scope:hm/notify,evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: 'update_ticket', params: slack_ticket_update).call
    end
    it 'should add logger data for slack app mention in group channel' do
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:app_mention,src:slack,scope:channel,evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: 'APP_MENTION', params: slack_mention).call
    end

    it 'adds logger data for slack user app connected in dm' do
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:user_app_connected,src:slack,scope:dm,evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: 'USER_APP_CONNECTED', params: slack_mention(event: 'user_app_connected')).call
    end

    it 'adds logger data for slack message received for ticket created in dm' do
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:message_received,src:slack,scope:dm,evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: 'MESSAGE_RECEIVED', params: slack_mention(event: 'message_received')).call
    end

    it 'should add logger data for slack reply for ticket created in dm' do
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:fs_service_bot_slack_add_reply_or_note_in_dm,src:slack,body:reply_body,scope:dm,evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: 'FS_SERVICE_BOT_SLACK_ADD_REPLY_OR_NOTE_IN_DM', params: slack_reply).call
    end

    it 'adds logger data for slack note for ticket created in dm' do
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:fs_service_bot_add_private_note_in_dm,src:slack,body:private_note_body,scope:dm,evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: 'FS_SERVICE_BOT_ADD_PRIVATE_NOTE_IN_DM', params: slack_note).call
    end

    it 'adds logger data for slack va not confiured event' do
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:va_not_configured,src:slack,scope:hm/notify,evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: 'va_not_configured', params: slack_mention(event: 'va_not_configured')).call
    end

    it "adds logger data for slack fs_service_bot_ticket_group_field_changed_in_dm event" do
      action_id = 'FS_SERVICE_BOT_TICKET_GROUP_FIELD_CHANGED_IN_DM'
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:fs_service_bot_ticket_group_field_changed_in_dm,src:slack,scope:dm,evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: action_id, params: slack_experience_req(action_id, 'dm')).call
    end

    context 'when slack intent api is invoked' do
      SLACK_INTENT_TYPES.each do |val|
        it "adds logger data for #{val} intent type" do
          params = slack_intent_req(intent_type: val)
          logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:#{val.downcase},src:slack,scope:#{params[:channel_context][:scope]},evt:,fid:,sub_res:"
          expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
          VirtualAgent::Metrics.new(type: val, params: params).call
        end
      end

      SLACK_INTENT_EVENT_TYPES.each do |val|
        it "adds logger data for #{val} event type" do
          params = slack_intent_req(event_type: val)
          logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:#{val.downcase},src:slack,scope:#{params[:channel_context][:scope]},evt:,fid:,sub_res:"
          expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
          VirtualAgent::Metrics.new(type: val, params: params).call
        end
      end

      # Covers VirtualAgent::Metrics slack EVENTS_MAP entries using channel_context[:scope]
      # (metrics.rb MESSAGE / FEEDBACK / FORM_FALLBACK / UNKNOWN / SUGGEST_TICKET_CREATION lambdas).
      context 'when A3 Slack callback intent metric types are tracked' do
        let(:a3_slack_metric_params) do
          base = slack_intent_req
          base.merge(channel_context: base[:channel_context].merge(scope: 'GROUP')).with_indifferent_access
        end

        %i[MESSAGE FEEDBACK FORM_FALLBACK UNKNOWN SUGGEST_TICKET_CREATION].each do |intent_sym|
          it "adds logger data for #{intent_sym} including ,scope:# from channel_context" do
            logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:#{intent_sym.to_s.downcase},src:slack,scope:GROUP,evt:,fid:,sub_res:"
            expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
            VirtualAgent::Metrics.new(type: intent_sym, params: a3_slack_metric_params, source: :slack).call
          end
        end
      end
    end

    context 'when experience api is invoked for slack action ids' do
      SLACK_ACTION_IDS.each do |val|
        it "adds logger data for slack #{val} event" do
          scope = val.to_s.include?('GROUP') ? 'channel' : 'dm'
          logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:#{val.downcase},src:slack,scope:#{scope},evt:,fid:,sub_res:"
          expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
          VirtualAgent::Metrics.new(type: val, params: slack_experience_req(val, scope)).call
        end
      end
    end

    context 'when experience api is invoked for msteams action ids' do
      MSTEAMS_ACTION_IDS.each do |val|
        it "adds logger data for msteams #{val} event" do
          scope = val.to_s.include?('GROUP') ? 'group' : 'dm'
          logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:#{val.downcase},src:ms_teams,scope:#{scope},evt:,fid:,sub_res:"
          expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
          VirtualAgent::Metrics.new(type: val, params: msteams_experience_req(val, scope), source: :ms_teams).call
        end
      end
    end

    context 'when user interacts with msteams action buttons' do
      MSTEAMS_TASK_ACTIONS.each do |val|
        it "adds logger data for msteams #{val} task action id" do
          logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:#{val.downcase},src:ms_teams,scope:dm,evt:,fid:,sub_res:"
          expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
          VirtualAgent::Metrics.new(type: val, params: msteams_task_action(val), source: :ms_teams).call
        end
      end

      MSTEAMS_INTERACTIVE_ACTION_IDS.each do |val|
        it "adds logger data for msteams #{val} interactive action id" do
          logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:#{val.downcase},src:ms_teams,scope:dm,evt:,fid:,sub_res:"
          expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
          VirtualAgent::Metrics.new(type: val, params: msteams_interactive_action(val), source: :ms_teams).call
        end
      end
    end

    context 'when msteams intent api is invoked' do
      MSTEAMS_INTENT_TYPES.each do |val|
        it "adds logger data for msteams #{val} intent type" do
          logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:#{val.downcase},src:ms_teams,scope:DM,evt:,fid:,sub_res:"
          expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
          VirtualAgent::Metrics.new(type: val, params: msteams_intent_req(val), source: :ms_teams).call
        end
      end
    end

    context 'when message api is invoked for msteams group handlers' do
      GROUP_COMMANDS.each do |val|
        it "adds logger data for msteams #{val} event" do
          logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:#{val.downcase},src:ms_teams,scope:group,evt:,fid:,sub_res:"
          expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
          VirtualAgent::Metrics.new(type: val, params: message_controller_payload(val), source: :ms_teams).call
        end
      end
    end

    context 'when MESSAGE_RECEIVED event is invoked for MS_TEAMS' do
      it "adds logger data for group scope event" do
        logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:message_received,src:ms_teams,scope:group,evt:,fid:,sub_res:"
        expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
        VirtualAgent::Metrics.new(type: 'MESSAGE_RECEIVED', params: { group_id: 123 }, source: :ms_teams).call
      end
      it "adds logger data for dm scope event" do
        logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:message_received,src:ms_teams,scope:dm,evt:,fid:,sub_res:"
        expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
        VirtualAgent::Metrics.new(type: 'MESSAGE_RECEIVED', params: { }, source: :ms_teams).call
      end
    end

    it 'adds logger data for msteams workspace app connected event' do
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:workspace_app_connected,src:ms_teams,scope:dm,evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: 'WORKSPACE_APP_CONNECTED', params: msteams_workspace_app_connected, source: :ms_teams).call
    end

    it 'should add logger data for msteams note for ticket created' do
      Thread.current[:message_uuid] = '7a53e874-2103-4eed-9d5e-66b0cd527ee1'
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:add_private_note,src:ms_teams,scope:dm,evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: 'add_private_note', params: msteams_params({ "action": 'add_private_note' }), source: :ms_teams).call
    end

    it 'should add logger data for msteams reply for ticket created' do
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:ticket_reply,src:ms_teams,scope:dm,evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: 'ticket_reply', params: msteams_params({ "action": 'ticket_reply' }), source: :ms_teams).call
    end

    it 'should add logger data for msteams approval approve for ticket created' do
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:approval_approve,src:ms_teams,body:Approve,scope:dm,evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: 'approval_approve', params: msteams_params({ "action": 'approval_approve', "approved_remark": 'Approve' }), source: :ms_teams).call
    end

    it 'should add logger data for msteams approval reject for ticket created' do
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:approval_reject,src:ms_teams,body:Reject,scope:dm,evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: 'approval_reject', params: msteams_params({ "action": 'approval_reject', "rejected_remark": 'Reject' }), source: :ms_teams).call
    end

    it 'should add logger data for msteams approval reply note for ticket created' do
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:approval_reply_note,src:ms_teams,body:Reply note,scope:dm,evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: 'approval_reply_note', params: msteams_params({ "action": 'approval_reply_note', "reply_note": 'Reply note' }), source: :ms_teams).call
    end

    it 'should add logger data for msteams approval private note for ticket created' do
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:approval_private_note,src:ms_teams,body:Private Note,scope:dm,evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: 'approval_private_note', params: msteams_params({ "action": 'approval_private_note', "private_note": 'Private Note' }), source: :ms_teams).call
    end

    it 'adds logger data for msteams sr approval event' do
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:sr_approval,src:ms_teams,scope:hm/notify,evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: 'sr_approval', params: msteams_sr_approval, source: :ms_teams).call
    end

    it 'adds logger data for msteams change approval event' do
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:change_approval,src:ms_teams,scope:hm/notify,evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: 'change_approval', params: msteams_sr_approval, source: :ms_teams).call
    end

    it 'adds logger data for msteams workspace_app_disconnected event' do
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:workspace_app_disconnected,src:ms_teams,scope:dm,evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(nil)
      VirtualAgent::Metrics.new(type: 'WORKSPACE_APP_DISCONNECTED', params: workspace_app_disconnected, source: :ms_teams).call
    end

    it 'adds logger data for msteams user_app_connected event' do
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:user_app_connected,src:ms_teams,scope:dm,evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(nil)
      VirtualAgent::Metrics.new(type: 'USER_APP_CONNECTED', params: user_app_connected, source: :ms_teams).call
    end

    it 'adds logger data for msteams user_app_disconnected event' do
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:user_app_disconnected,src:ms_teams,scope:dm,evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(nil)
      VirtualAgent::Metrics.new(type: 'USER_APP_DISCONNECTED', params: user_app_disconnected, source: :ms_teams).call
    end

    it 'should render error data' do
      allow(Rails.logger).to receive(:info)
      expect(Rails.logger).to receive(:info).with(/while logging Virtual agent metric with uuid/).at_least(:once)
      VirtualAgent::Metrics.new(type: 'approval_approve', params: nil).call
    end

    it 'should not throw error on invalid source type ' do
      expect { described_class.new(type: 'approval_approve', params: nil, source: :invalid).call }.not_to raise_error
    end

    it 'should add logger data for ticket_status_or_priority_changed' do
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:ticket_status_or_priority_changed,src:ms_teams,scope:hm/notify,evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: 'ticket_status_or_priority_changed', params: notification_worker_payload, source: :ms_teams).call
    end

    it 'should add logger data for group_updated' do
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:group_updated,src:ms_teams,scope:hm/notify,evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: 'group_updated', params: notification_worker_payload, source: :ms_teams).call
    end
  end

  context 'Virtual agent loggers added for Support portal actions' do
    context 'when support portal intent api is invoked' do
      SUPPORT_PORTAL_INTENT_TYPES.each do |val|
        it "adds logger data for support portal #{val} intent type" do
          logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:#{val.to_s.downcase},src:support_portal,scope:dm,evt:,fid:,sub_res:"
          expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
          VirtualAgent::Metrics.new(type: val, params: support_portal_intent_req(val), source: :support_portal).call
        end
      end
    end

    context 'when MESSAGE_RECEIVED event is invoked for Support Portal' do
      it "adds logger data" do
        logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:message_received,src:support_portal,scope:dm,evt:,fid:,sub_res:"
        expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
        VirtualAgent::Metrics.new(type: 'MESSAGE_RECEIVED', params: { }, source: :support_portal).call
      end
    end
  end

  def gchat_intent_req(intent_type:, scope: 'DM')
    {
      product: 'freshservice',
      account_id: Account.current.id.to_s,
      query_text: 'printer issues',
      channel_context: {
        scope: scope,
        channel_type: 'GCHAT',
        user_email: 'agent@example.com',
        channel_id: 7839866231326600794,
        channel_unique_id: 'spaces/AAAAxxxxxxx'
      },
      responses: [
        { intent_type: intent_type.to_s }
      ]
    }.with_indifferent_access
  end

  context 'Virtual agent loggers added for Gchat' do
    gchat_intent_types = %i[app_mention message_received solution_articles service_items static_actions
                            smalltalk unknown loading service_request_multiturn create_service_request
                            create_service_request_edited create_service_request_partial_form
                            create_service_request_complex_form review_service_request].freeze
    gchat_intent_types.each do |intent_type|
      it "adds logger data for gchat #{intent_type} intent in DM scope" do
        logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:#{intent_type},src:gchat,scope:DM,evt:,fid:,sub_res:"
        expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
        VirtualAgent::Metrics.new(
          type: intent_type,
          params: gchat_intent_req(intent_type: intent_type, scope: 'DM'),
          source: :gchat
        ).call
      end

      it "adds logger data for gchat #{intent_type} intent in GROUP scope" do
        logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:#{intent_type},src:gchat,scope:GROUP,evt:,fid:,sub_res:"
        expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
        VirtualAgent::Metrics.new(
          type: intent_type,
          params: gchat_intent_req(intent_type: intent_type, scope: 'GROUP'),
          source: :gchat
        ).call
      end
    end
  end

  context 'Virtual agent loggers added for gen AI features' do
    GEN_AI_FEATURES.each do |val|
      it "adds logger data for fresh-service gen AI #{val} event" do
        logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:#{val},src:freshservice,body:,evt:,fid:,sub_res:"
        expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
        VirtualAgent::Metrics.new(type: val, params: {}, source: :freshservice).call
      end
    end

    it "logs freddy_insight params" do
      params = {enabled: true}
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:freddy_insights,src:freshservice,body:#{params},evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: 'freddy_insights', params: params, source: :freshservice).call
    end

    it "logs user_privilege_access metric" do
      params = {
        user_id: User.current&.id,
        ai_freddy_insights: true,
        analytics_view_tickets: true
      }
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:user_privilege_access,src:freshservice,body:#{params},evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: 'user_privilege_access', params: params,  source: :freshservice).call
    end

    it "logs freddy_page metric" do
      params = {event_type: 'button_clicked'}
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:freddy_page,src:freshservice,body:#{params},evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: 'freddy_page', params: params,  source: :freshservice).call
    end
    it "logs Kb_insights metric" do
      params = {event_type: 'page_opened'}
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:kb_insights,src:freshservice,body:#{params},evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: 'kb_insights', params: params,  source: :freshservice).call
    end

    it "logs single_click_copilot_license_assignment metric" do
      params = {account_id: 123, user_id: 456, event_type: 'banner_shown'}
      # user_id method uses params[:user_id] if present, otherwise User.current&.id
      # Since params has user_id: 456, it will use 456
      logging_text = "acc_id:#{Account.current.id},usr_id:456,act:single_click_copilot_license_assignment,src:freshservice,body:#{params},evt:banner_shown,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: 'single_click_copilot_license_assignment', params: params, source: :freshservice, event_type: 'banner_shown').call
    end

    it "logs ticket_summary metrics" do
      params = ActionController::Parameters.new({
                                                  event_type: 'ticket_summary',
                                                  context: {
                                                    ticket_id: 1234
                                                  }
                                                })
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:ticket_summary,src:freshservice,body:#{params[:context].to_json},evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: 'ticket_summary', params: params,  source: :freshservice).call
    end

    it "logs ticket_summary metrics if module name is ticket" do
      params = ActionController::Parameters.new({
                                                  event_type: 'ticket_summary',
                                                  module_id: 1234,
                                                  module_name: 'Ticket'
                                                })
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:ticket_summary,src:freshservice,body:#{{'ticket_id': 1234}.to_json},evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: 'ticket_summary', params: params,  source: :freshservice).call
    end

    it 'logs response_suggestor metrics with only allowed extra params' do
      params = ActionController::Parameters.new({
        event_type: 'response_suggester',
        module_id: 1234,
        module_name: 'Ticket'
      })
      params = params.merge(
        intent: 'confirm_resolution',
        reply_using_ai: false,
        dummy_param: 'dummy_value'
      )
      expect(FsLogger).to receive(:virtual_agent) do |log_text|
        expect(log_text).to include('reply_using_ai')
        expect(log_text).not_to include('dummy_param')
      end.and_return(true)
      VirtualAgent::Metrics.new(type: 'response_suggester', params: params,  source: :freshservice).call
    end

    it "logs ticket_summary metrics with no module" do
      params = ActionController::Parameters.new({
                                                  event_type: 'ticket_summary',
                                                  module_id: 1234,
                                                  module_name: 'Not_Ticket'
                                                })
      logging_text = "acc_id:#{Account.current.id},usr_id:#{User.current&.id},act:ticket_summary,src:freshservice,body:#{},evt:,fid:,sub_res:"
      expect(FsLogger).to receive(:virtual_agent).with(logging_text).and_return(true)
      VirtualAgent::Metrics.new(type: 'ticket_summary', params: params,  source: :freshservice).call
    end
  end
end
