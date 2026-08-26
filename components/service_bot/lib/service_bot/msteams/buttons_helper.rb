# frozen_string_literal: true
class ServiceBot::Msteams::ButtonsHelper
  include ServiceBot::Actions::ButtonAccessHelper

  def initialize(params:)
    @ticket = params[:ticket]
    @approval = params[:approval]
    @set_default_locale = params[:set_default_locale]
  end

  def construct_buttons_list(list)
    buttons_list = []
    list.each do |type|
      resp = send("#{type}_button")
      buttons_list.push(resp) if resp
    end
    buttons_list
  end

  private

  def group_conversation_reply_button
    { action_id: 'FS_SERVICE_BOT_MSTEAMS_OPEN_CONVERSATION_FORM_IN_GROUP', title: 'conversation_reply', value: payload_value }
  end

  def conversation_reply_button
    { action_id: 'FS_SERVICE_BOT_MSTEAMS_OPEN_CONVERSATION_FORM_IN_DM', title: 'conversation_reply', value: payload_value } if reply_access? || private_note_access?
  end

  def ticket_approval_status_button
    { action_id: 'FS_SERVICE_BOT_MSTEAMS_OPEN_APPROVAL_STATUS_FORM_IN_DM', title: 'approval_status', value: payload_value } if show_ticket_approval_status?
  end

  def approval_approval_status_button
    { action_id: 'FS_SERVICE_BOT_MSTEAMS_OPEN_APPROVAL_STATUS_FORM_IN_DM', title: 'approval_status', value: payload_value } if show_approval_approval_status?
  end

  def approve_button
    { "action_id": 'FS_SERVICE_BOT_MSTEAMS_OPEN_APPROVAL_FORM_IN_DM', title: 'approve', value: payload_value(approval_action: 'approval_approve') } if show_approval_form?
  end

  def reject_button
    { action_id: 'FS_SERVICE_BOT_MSTEAMS_OPEN_APPROVAL_FORM_IN_DM', title: 'reject', value: payload_value(approval_action: 'approval_reject') } if show_approval_form?
  end

  def group_update_ticket_button
    { action_id: "FS_SERVICE_BOT_MSTEAMS_OPEN_UPDATE_TICKET_FORM_IN_GROUP", title: 'update', value: payload_value } if @ticket.group
  end

  def conversation_change_reply_button
    { action_id: 'FS_SERVICE_BOT_MSTEAMS_CHANGE_CONVERSATION_FORM_IN_DM', title: 'conversation_reply', value: payload_value } if agent_change_access?(@ticket) || requester_change_access?(@ticket)
  end

  def payload_value(approval_action: nil)
    {}.tap do |output|
      output[:ticket_id] = @ticket.display_id if @ticket.present?
      output[:approval_id] = @approval.id if @approval.present?
      output[:approval_action] = approval_action if approval_action.present?
      output[:approvable_type] = @approval.approvable_type if @approval.present?
      output[:set_default_locale] =  @set_default_locale if @set_default_locale
    end
  end
end
