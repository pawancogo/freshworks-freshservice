# frozen_string_literal: true
module ConversationsExpectedPayloadHelper
  # Matches ServiceBot::ExperienceHandler::Slack::RecentConversations#format_date
  def format_slack_conversation_timestamp(date)
    (Date.current.year == date.year) ? date.strftime('%a, %b %-d %l:%M %p') : date.strftime('%a, %Y, %b %-d %l:%M %p')
  end

  def conversation_output(options = { })
    ticket = options[:ticket]
    note1 = options.fetch(:note1)
    note2 = options.fetch(:note2)
    user_name = options[:user_name]
    line1 = "#{user_name}  #{format_slack_conversation_timestamp(note1.created_at)}   \n\n #{note1.body}"
    line2 = "#{user_name}  #{format_slack_conversation_timestamp(note2.created_at)}   \n\n #{note2.body}"
    {type: "VIEW_UPDATE", view: {"type" => "modal", "callback_id" => "FS_SERVICE_BOT_SLACK_ADD_REPLY_OR_NOTE_IN_DM", "private_metadata" => "{\"ticket_id\":#{ticket.display_id}}", "title" => {"type" => "plain_text", "text" => "Recent conversations", "emoji" => true}, "submit" => {"type" => "plain_text", "text" => "Submit", "emoji" => true}, "close" => {"type" => "plain_text", "text" => "Cancel", "emoji" => true}, "blocks" => [{"type" => "section", "text" => {"type" => "plain_text", "text" => "📝  This section will display up to 5 recent conversations", "emoji" => true}}, {"type" => "divider"}, {"type" => "section", "text" => {"type" => "mrkdwn", "text" => line1}}, {"type" => "divider"}, {"type" => "section", "text" => {"type" => "mrkdwn", "text" => line2}}, {"block_id" => "reply", "type" => "input", "element" => {"type" => "plain_text_input", "placeholder" => {"type" => "plain_text", "text" => "Add your reply here"}, "multiline" => true, "action_id" => "body"}, "label" => {"type" => "plain_text", "text" => " ", "emoji" => true}}, {"block_id" => "chkbox_private_note", "type" => "actions", "elements" => [ {"type" => "checkboxes", "options" => [{"text" => {"type" => "mrkdwn", "text" => "Add as Private Note" }, "value" => "private_note"}], "action_id" => "private_note-action"} ]}]}}
  end

  def no_recent_conversation_output(options = { })
    {type: "VIEW_UPDATE", view: {"type" => "modal", "callback_id" => "FS_SERVICE_BOT_SLACK_ADD_REPLY_OR_NOTE_IN_DM", "private_metadata" => "{\"ticket_id\":#{options[:ticket].display_id}}", "title" => {"type" => "plain_text", "text" => "Recent conversations", "emoji" => true}, "submit" => {"type" => "plain_text", "text" => "Submit", "emoji" => true}, "close" => {"type" => "plain_text", "text" => "Cancel", "emoji" => true}, "blocks" => [{"block_id" => "no_recent_conversations", "type" => "section", "text" => {"type" => "plain_text", "text" => "📝  No recent conversations have been added to this ticket", "emoji" => true}}, {"block_id" => "reply", "type" => "input", "element" => {"type" => "plain_text_input", "placeholder" => {"type" => "plain_text", "text" => "Add your reply here"}, "multiline" => true, "action_id" => "body"}, "label" => {"type" => "plain_text", "text" => " ", "emoji" => true}}, {"block_id" => "chkbox_private_note", "type" => "actions", "elements" => [ {"type" => "checkboxes", "options" => [{"text" => {"type" => "mrkdwn", "text" => "Add as Private Note" }, "value" => "private_note"}], "action_id" => "private_note-action"} ]}]}}
  end

  def error_view_output
    {type: "VIEW_UPDATE", view: {"type" => "modal", "title" => {"type" => "plain_text", "text" => "Add Reply", "emoji" => true}, "close" => {"type" => "plain_text", "text" => "OK", "emoji" => true}, "blocks" => [{"type" => "section", "text" => {"type" => "plain_text", "text" => ":warning: Sorry, you do not have access to perform this action.", "emoji" => true}}]}}
  end

  def open_conversations_with_updated_reply(options = {})
    ticket = options[:ticket]
    reference_note = ticket.conversation_with_sources_included(source: %w[note email]).last
    ts = format_slack_conversation_timestamp(reference_note.created_at)
    {type: "VIEW_UPDATE", view: {"type" => "modal", "callback_id" => "FS_SERVICE_BOT_SLACK_ADD_REPLY_OR_NOTE_IN_DM", "private_metadata" => "{\"ticket_id\":#{ticket.display_id}}", "title" => {"type" => "plain_text", "text" => "Recent conversations", "emoji" => true}, "submit" => {"type" => "plain_text", "text" => "Submit", "emoji" => true}, "close" => {"type" => "plain_text", "text" => "Cancel", "emoji" => true}, "blocks" => [{"type" => "section", "text" => {"type" => "plain_text", "text" => "📝  This section will display up to 5 recent conversations", "emoji" => true}}, {"type" => "divider"}, {"type" => "section", "text" => {"type" => "mrkdwn", "text" => "#{options[:user_name]}  #{ts}   \n\n #{options[:note]}"}}, {"block_id" => "reply", "type" => "input", "element" => {"type" => "plain_text_input", "placeholder" => {"type" => "plain_text", "text" => "Add your reply here"}, "multiline" => true, "action_id" => "body"}, "label" => {"type" => "plain_text", "text" => " ", "emoji" => true}}, {"block_id" => "chkbox_private_note", "type" => "actions", "elements" => [ {"type" => "checkboxes", "options" => [{"text" => {"type" => "mrkdwn", "text" => "Add as Private Note" }, "value" => "private_note"}], "action_id" => "private_note-action"} ]}]}}
  end

  def open_conversation_form_with_error_message(options = {})
    {type: "VIEW_UPDATE", view: {"type" => "modal", "callback_id" => "FS_SERVICE_BOT_SLACK_ADD_REPLY_OR_NOTE_IN_DM", "private_metadata" => "{\"ticket_id\":#{options[:ticket].display_id}}", "title" => {"type" => "plain_text", "text" => "Recent conversations", "emoji" => true}, "submit" => {"type" => "plain_text", "text" => "Submit", "emoji" => true}, "close" => {"type" => "plain_text", "text" => "Cancel", "emoji" => true}, "blocks" => [{"block_id" => "no_recent_conversations", "type" => "section", "text" => {"type" => "plain_text", "text" => "📝  No recent conversations have been added to this ticket", "emoji" => true}}, {"block_id" => "reply", "type" => "input", "element" => {"type" => "plain_text_input", "placeholder" => {"type" => "plain_text", "text" => "Add your reply here"}, "multiline" => true, "action_id" => "body"}, "label" => {"type" => "plain_text", "text" => " ", "emoji" => true}}, {"block_id" => "chkbox_private_note", "type" => "actions", "elements" => [ {"type" => "checkboxes", "options" => [{"text" => {"type" => "mrkdwn", "text" => "Add as Private Note" }, "value" => "private_note"}], "action_id" => "private_note-action"} ]}, {"type" => "section", "text" => {"type" => "plain_text", "text" => "#{options[:message]}", "emoji" => true}}]}}
  end

  def open_conversation_form_with_access_denied_error_message(options = { })
    {type: "VIEW_UPDATE", view: {"type" => "modal", "title" => {"type" => "plain_text", "text" => "Add Reply", "emoji" => true}, "close" => {"type" => "plain_text", "text" => "OK", "emoji" => true}, "blocks" => [{"type" => "section", "text" => {"type" => "plain_text", "text" => options[:message], "emoji" => true}}]}}
  end
end
