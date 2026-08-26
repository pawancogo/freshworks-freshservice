# frozen_string_literal: true
module OpenApprovalStatusModalExpectedPayloadHelper
  def expected_payload(params:)
    approval = params[:approval]
    { type: "VIEW_UPDATE", view: { "type" => "modal", "title" => { "type" => "plain_text", "text" => "#{I18n.t('answer_bot.templates.approval_status_title')}", "emoji" => true }, "close" => { "type" => "plain_text", "text" => "#{I18n.t('answer_bot.templates.close')}", "emoji" => true }, "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => "#{I18n.t('answer_bot.templates.to_be_approved_by')}: *#{ params[:approval_type] || I18n.t("itil.ticket.approvals.everyone")}*" } }, { "type" => "section", "text" => { "type" => "mrkdwn", "text" => " " } }, { "type" => "divider" }, { "type" => "section", "text" => { "type" => "mrkdwn", "text" => " " } }, { "type" => "context", "elements" => [{ "type" => "image", "image_url" => "#{params[:approver_image] || default_approver_image}", "alt_text" => "#{approval.member.name}" }, { "type" => "mrkdwn", "text" => "*#{params[:user_handle] || approval.member.name}*" }] }, { "type" => "context", "elements" => [{ "type" => "mrkdwn", "text" => "#{get_approval_status(approval)}" }] }, { "type" => "context", "elements" => [{ "type" => "mrkdwn", "text" => "*#{I18n.t('answer_bot.templates.remarks')}*: #{params[:approval].latest_remark || '--'}" }] }] } }
  end

  def expected_already_approved_rejected_payload(params:)
    approval = params[:approval]
    { type: "VIEW_UPDATE", view: { "type" => "modal", "title" => { "type" => "plain_text", "text" => "#{I18n.t('answer_bot.templates.approval_status_title')}", "emoji" => true }, "close" => { "type" => "plain_text", "text" => "#{I18n.t('answer_bot.templates.close')}", "emoji" => true }, "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => "#{I18n.t('answer_bot.templates.to_be_approved_by')}: *#{ params[:approval_type] || I18n.t("itil.ticket.approvals.everyone")}*" } }, { "type" => "context", "elements" => [{ "type" => "mrkdwn", "text" => ":information_source:  #{params[:already_approved_rejected_msg]}" }] }, { "type" => "section", "text" => { "type" => "mrkdwn", "text" => " " } }, { "type" => "divider" }, { "type" => "section", "text" => { "type" => "mrkdwn", "text" => " " } }, { "type" => "context", "elements" => [{ "type" => "image", "image_url" => "#{params[:approver_image] || default_approver_image}", "alt_text" => "#{approval.member.name}" }, { "type" => "mrkdwn", "text" => "*#{params[:user_handle] || approval.member.name}*" }] }, { "type" => "context", "elements" => [{ "type" => "mrkdwn", "text" => "#{get_approval_status(approval)}" }] }, { "type" => "context", "elements" => [{ "type" => "mrkdwn", "text" => "*#{I18n.t('answer_bot.templates.remarks')}*: #{params[:approval].latest_remark || '--'}" }] }] } }
  end

  def expected_approval_cancelled_payload(params:)
    { type: "VIEW_UPDATE", view: { "type" => "modal", "title" => { "type" => "plain_text", "text" => "#{I18n.t('answer_bot.templates.approval_status_title')}", "emoji" => true }, "close" => { "type" => "plain_text", "text" => "#{I18n.t('answer_bot.templates.close')}", "emoji" => true }, "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => "#{ I18n.t('integrations.slack_template.approval_completed_already', human_display_id: params[:ticket].human_display_id, status: 'cancelled')}" } }] } }
  end

  def expected_invalid_ticket_payload
    { type: "VIEW_UPDATE", view: { "type" => "modal", "title" => { "type" => "plain_text", "text" => "#{I18n.t('answer_bot.templates.approval_status_title')}", "emoji" => true }, "close" => { "type" => "plain_text", "text" => "#{I18n.t('answer_bot.templates.close')}", "emoji" => true }, "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => "#{ I18n.t('answer_bot.templates.invalid_ticket')}" } }] } }

  end

  def default_approver_image
    "https://assets.freshservice.com/service-bot-slack/avatar.png"
  end

  def get_approval_status(approval)
    status = Itil::Approval::APPROVAL_NAMES_BY_KEY[approval.approval_status]
    status.in?([:approved, :rejected]) ? I18n.t("answer_bot.slack.#{status}") : I18n.t("answer_bot.slack.pending")
  end
end
