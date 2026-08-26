# frozen_string_literal: true
module ConfirmationMessageExpectedPayloadHelper
  def expected_payload(params:)
    ticket = params[:ticket]
    {
      is_markdown: false,
      body: {
        "SLACK" => {
          "text" => "#{I18n.t('integrations.slack_template.ticket.reference')}",
          "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => "#{I18n.t('integrations.slack_template.ticket.reference')}" } }, { "type" => "divider" }, { "type" => "section", "text" => { "type" => "mrkdwn", "text" => "*<#{Rails.application.routes.url_helpers.support_ticket_url(id: ticket.display_id, host: Account.current.host, protocol: 'https')}|[##{ticket.human_display_id}]>* \n\n *#{ticket.subject}*" } }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "#{I18n.t('integrations.slack_template.ticket.status',  status_name: "#{ticket.requester_status_name}" )}" }] },
                       { "type" => "actions", "elements" => send("#{params[:payload_type]}", ticket) }] } },
      "realm": "slack",
      "realm_thread_id": nil,
      "realm_workspace_id": nil,
      "reference_id": nil,
      "user_email": "#{User.current.email}"
    }
  end

  private

  def default(ticket)
    [
      { "type" => "button", "text" => { "type" => "plain_text", "text" => "#{I18n.t("answer_bot.templates.conversation_reply")}", "emoji" => true }, "action_id" => "FS_SERVICE_BOT_OPEN_REPLY_MODAL_IN_DM", "value" => "{\"ticket_id\":#{ticket.display_id}}" }
    ]
  end

  def expected_payload_without_reply_button(params:)
    ticket = params[:ticket]
    {
      is_markdown: false,
      body: { "SLACK" => { "text" => "#{I18n.t('integrations.slack_template.ticket.reference')}", "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => "#{I18n.t('integrations.slack_template.ticket.reference')}" } }, { "type" => "divider" }, { "type" => "section", "text" => { "type" => "mrkdwn", "text" => "*<#{Rails.application.routes.url_helpers.support_ticket_url(id: ticket.display_id, host: Account.current.host, protocol: 'https')}|[##{ticket.human_display_id}]>* \n\n *#{ticket.subject}*" } }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "#{I18n.t('integrations.slack_template.ticket.status',  status_name: "#{ticket.requester_status_hash[:name]}" )}" }] }] } },
      "realm": "slack",
      "realm_thread_id": nil,
      "realm_workspace_id": nil,
      "reference_id": nil,
      "user_email": "#{User.current.email}"
    }
  end

  def expected_payload_with_approval_status_button(params:)
    ticket = params[:ticket]
    {
      is_markdown: false,
      body: { "SLACK" => { "text" => "#{I18n.t('integrations.slack_template.ticket.reference')}", "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => "#{I18n.t('integrations.slack_template.ticket.reference')}" } }, { "type" => "divider" }, { "type" => "section", "text" => { "type" => "mrkdwn", "text" => "*<#{Rails.application.routes.url_helpers.support_ticket_url(id: ticket.display_id, host: Account.current.host, protocol: 'https')}|[##{ticket.human_display_id}]>* \n\n *#{ticket.subject}*" } }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "#{I18n.t('integrations.slack_template.ticket.status',  status_name: "#{ticket.status_name}" )}" }, { "type" => "mrkdwn", "text" => "#{I18n.t('integrations.slack_template.ticket.priority', priority_name: ticket.priority_name) }" }, { "type" => "mrkdwn", "text" => "#{ I18n.t('integrations.slack_template.ticket.due_by', due_by: DateTime.parse(ticket.due_by.to_s).strftime('%s'))}" }] }, { "type" => "actions", "elements" => [{ "type" => "button", "text" => { "type" => "plain_text", "text" => "#{I18n.t("answer_bot.templates.approval_status")}", "emoji" => true }, "action_id" => "FS_SERVICE_BOT_SLACK_OPEN_APPROVAL_STATUS_MODAL_IN_DM", "value" => "{\"ticket_id\":#{ticket.display_id}}" }] }] } },
      "realm": "slack",
      "realm_thread_id": nil,
      "realm_workspace_id": nil,
      "reference_id": nil,
      "user_email": "#{User.current.email}"
    }
  end

  def expected_payload_with_requested_items_button(params:)
    ticket = params[:ticket]
    {
      is_markdown: false,
      body: { "SLACK" => { "text" => "#{I18n.t('integrations.slack_template.ticket.reference')}", "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => "#{I18n.t('integrations.slack_template.ticket.reference')}" } }, { "type" => "divider" }, { "type" => "section", "text" => { "type" => "mrkdwn", "text" => "*<#{Rails.application.routes.url_helpers.support_ticket_url(id: ticket.display_id, host: Account.current.host, protocol: 'https')}|[##{ticket.human_display_id}]>* \n\n *#{ticket.subject}*" }, "accessory" => { "type" => "image", "image_url" => 'https://assets1.freshpo.com/assets/cdn-ignored/sprites/service-catalog/services-default-acf61fdd9817cb731e8c2c5c7ebe6927e51be5f1a2b1f8a0182adabd98a28a60.png', "alt_text" => "Image" } }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "#{I18n.t('integrations.slack_template.ticket.status',  status_name: "#{ticket.status_name}" )}" }, { "type" => "mrkdwn", "text" => "#{I18n.t('integrations.slack_template.ticket.priority', priority_name: ticket.priority_name) }" }, { "type" => "mrkdwn", "text" => "#{ I18n.t('integrations.slack_template.ticket.due_by', due_by: DateTime.parse(ticket.due_by.to_s).strftime('%s'))}" }] }, { "type" => "actions", "elements" => [{ "type" => "button", "text" => { "type" => "plain_text", "text" => "#{I18n.t("answer_bot.templates.sr_requested_items")}", "emoji" => true }, "action_id" => "FS_SERVICE_BOT_SLACK_OPEN_REQUESTED_ITEMS_MODAL", "value" => "{\"ticket_id\":#{ticket.display_id}}" }] }] } },
      "realm": "slack",
      "realm_thread_id": nil,
      "realm_workspace_id": nil,
      "reference_id": nil,
      "user_email": "#{User.current.email}"
    }
  end
end
