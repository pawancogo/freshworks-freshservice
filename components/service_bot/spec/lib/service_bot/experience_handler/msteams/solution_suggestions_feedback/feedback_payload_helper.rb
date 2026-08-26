# frozen_string_literal: true
module FeedbackPayloadHelper
  def params(group_id: nil)
    {
      'event': 'INTERACTION',
      'app_users': [
        {
          'profile': {
            'profile_unique_id': User.current.email,
            'external_user_id"': 'd220e5d4-f0fd-4ad6-92f7-628c59b4c57d'
          },
          'user_id': '7839866231327305849'
        }
      ],
      "client": {
        'account_id': Account.current.id,
        'channel_id': '7839866231326603920',
        'organisation_id': '460350611790661229'
      },
      'channel_type': 'MS_TEAMS',
      'action_block': {
        group_id: group_id,
        'payload_type': 'submit',
        'scope': 'personal',
        'action_id': 'message',
        'payload': {
          'replyToId': '1618518527644',
          'conversation': { id: 'test=1' },
          'value': {
            'conversation_id': 'b075179c-c9cb-4e24-9c9a-3ef432279aa9',
            'context': {
              'channel_type' => 'MS_TEAMS',
              'group_id' => group_id,
              'channel_thread_id' => '1',
              'user_email' => User.current.email
            }
          }
        }
      },
      'version': 'channel',
      'id': 'msteams'
    }
  end

  def dm_thumbs_up_payload
    { is_markdown: true, body: { "MS_TEAMS" => { "type" => "MESSAGE", "text" => I18n.t('answer_bot.templates.thanks_for_feedback_msg') } }, realm: "ms_teams", user_email: User.current.email, act_as: "bot" }
  end

  def group_thumbs_down_payload
    { is_markdown: true, body: { "MS_TEAMS" => { "type" => "ADAPTIVE_CARD", "card_info" => { "type" => "AdaptiveCard", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" =>  I18n.t('answer_bot.templates.not_helpful_feedback') , "weight" => "Default", "wrap" => true }] }, { "type" => "Container", "items" => [{ "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "auto", "items" => [{ "type" => "ActionSet", "actions" => [{ "type" => "Action.Submit", "title" => "Raise a ticket", "data" => { "msteams" => { "type" => "task/fetch" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_OPEN_INCIDENT_FORM_IN_GROUP", "description" => nil, "trace_id" => nil, "conversation_id" => "b075179c-c9cb-4e24-9c9a-3ef432279aa9" } }], "horizontalAlignment" => "Left" }] }] }] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.4", "msteams" => { "width" => "Full" } } } }, realm: "ms_teams", realm_thread_id: "1", group_id: "7839866231326603920", act_as: "bot" }
  end

  def dm_thumbs_down_payload
    { is_markdown: true, body: { "MS_TEAMS" => { "type" => "ADAPTIVE_CARD", "card_info" => { "type" => "AdaptiveCard", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" =>   I18n.t('answer_bot.templates.not_helpful_feedback') , "weight" => "Default", "wrap" => true }] }, { "type" => "Container", "items" => [{ "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "auto", "items" => [{ "type" => "ActionSet", "actions" => [{ "type" => "Action.Submit", "title" => "Raise a ticket", "data" => { "msteams" => { "type" => "task/fetch" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_OPEN_INCIDENT_FORM_IN_DM", "description" => nil, "trace_id" => nil, "conversation_id" => "b075179c-c9cb-4e24-9c9a-3ef432279aa9" } }], "horizontalAlignment" => "Left" }] }] }] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.4", "msteams" => { "width" => "Full" } } } }, realm: "ms_teams", user_email: User.current.email, act_as: "bot" }
  end

  def group_thumbs_up_payload
    { is_markdown: true, body: { "MS_TEAMS" => { "type" => "MESSAGE", "text" => I18n.t('answer_bot.templates.thanks_for_feedback_msg') } }, realm: "ms_teams", realm_thread_id: "1", group_id: "7839866231326603920", act_as: "bot" }
  end
end
