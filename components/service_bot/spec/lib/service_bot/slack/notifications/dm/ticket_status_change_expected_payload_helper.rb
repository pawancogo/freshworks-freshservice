# frozen_string_literal: true
module TicketStatusChangeExpectedPayloadHelper
  def expected_payload(params:)
    ticket = params[:ticket]
    { is_markdown: false,
      body: { "SLACK" => { "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => "#{I18n.t('answer_bot.slack.ticket_status_change',  doer: "*#{User.current.name}*", from_value: "*#{params[:from_status]}*", to_value: "*#{params[:to_status]}*" )}" } },
                                        { "type" => "divider" },
                                        { "type" => "section", "text" => { "type" => "mrkdwn", "text" => "*<#{Rails.application.routes.url_helpers.support_ticket_url(id: ticket.display_id, host: Account.current.host, protocol: 'https')}|[#{ticket.human_display_id}]>*" } },
                                        { "type" => "section", "text" => { "type" => "mrkdwn", "text" => "#{ticket.subject}" } },
                                        { "type" => "actions", "elements" => send("#{params[:payload_type]}", ticket) }] } },
      realm: "slack",
      realm_thread_id: nil,
      realm_workspace_id: nil,
      reference_id: nil,
      user_email: "#{User.current.email}"
    }

  end

  def default(ticket)
    [
      { "type" => "button", "text" => { "type" => "plain_text", "text" => "#{I18n.t("answer_bot.templates.conversation_reply")}", "emoji" => true }, "action_id" => "FS_SERVICE_BOT_OPEN_REPLY_MODAL_IN_DM", "value" => "{\"ticket_id\":#{ticket.display_id}}" },
      { "type" => "button", "text" => { "type" => "plain_text", "text" => "#{I18n.t("answer_bot.templates.update_properties")}", "emoji" => true }, "action_id" => "FS_SERVICE_BOT_SLACK_OPEN_UPDATE_TICKET_MODAL_IN_DM", "value" => "{\"ticket_id\":#{ticket.display_id}}" }
    ]
  end

  def without_reply_button(ticket)
    [
      { "type" => "button", "text" => { "type" => "plain_text", "text" => "#{I18n.t("answer_bot.templates.update_properties")}", "emoji" => true }, "action_id" => "FS_SERVICE_BOT_SLACK_OPEN_UPDATE_TICKET_MODAL_IN_DM", "value" => "{\"ticket_id\":#{ticket.display_id}}" }
    ]
  end

  def without_edit_button(ticket)
    [
      { "type" => "button", "text" => { "type" => "plain_text", "text" => "#{I18n.t("answer_bot.templates.conversation_reply")}", "emoji" => true }, "action_id" => "FS_SERVICE_BOT_OPEN_REPLY_MODAL_IN_DM", "value" => "{\"ticket_id\":#{ticket.display_id}}" }
    ]
  end

  def with_show_approval_status_button(ticket)
    [
      { "type" => "button", "text" => { "type" => "plain_text", "text" => "#{I18n.t("answer_bot.templates.conversation_reply")}", "emoji" => true }, "action_id" => "FS_SERVICE_BOT_OPEN_REPLY_MODAL_IN_DM", "value" => "{\"ticket_id\":#{ticket.display_id}}" },
      { "type" => "button", "text" => { "type" => "plain_text", "text" => "#{I18n.t("answer_bot.templates.update_properties")}", "emoji" => true }, "action_id" => "FS_SERVICE_BOT_SLACK_OPEN_UPDATE_TICKET_MODAL_IN_DM", "value" => "{\"ticket_id\":#{ticket.display_id}}" },
      { "type" => "button", "text" => { "type" => "plain_text", "text" => "#{I18n.t("answer_bot.templates.approval_status")}", "emoji" => true }, "action_id" => "FS_SERVICE_BOT_SLACK_OPEN_APPROVAL_STATUS_MODAL_IN_DM", "value" => "{\"ticket_id\":#{ticket.display_id}}" }
    ]
  end
end
