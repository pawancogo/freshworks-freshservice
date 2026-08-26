# frozen_string_literal: true
class ServiceBot::Actions::ButtonsHelper
  include ServiceBot::Actions::ButtonAccessHelper

  def initialize(params:)
    @ticket = params[:ticket]
    @approval = params[:approval]
    @is_home_tab = params[:is_home_tab]
    @page = params[:page]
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

  def conversation_reply_button
    { action_id: 'FS_SERVICE_BOT_OPEN_REPLY_MODAL_IN_DM', title: 'conversation_reply', value: payload_value } if reply_access? || private_note_access?
  end

  def ticket_approval_status_button
    { action_id: 'FS_SERVICE_BOT_SLACK_OPEN_APPROVAL_STATUS_MODAL_IN_DM', title: 'approval_status', value: payload_value } if show_ticket_approval_status?
  end

  def approval_approval_status_button
    { action_id: 'FS_SERVICE_BOT_SLACK_OPEN_APPROVAL_STATUS_MODAL_IN_DM', title: 'approval_status', value: payload_value } if show_approval_approval_status?
  end

  def update_properties_button
    { action_id: 'FS_SERVICE_BOT_SLACK_OPEN_UPDATE_TICKET_MODAL_IN_DM', title: 'update_properties', value: payload_value } if update_properties_access?
  end

  def approve_button
    { action_id: 'FS_SERVICE_BOT_SLACK_OPEN_APPROVE_MODAL_IN_DM', title: 'approve', value: payload_value, style: 'primary' } if show_approval_form?
  end

  def reject_button
    { action_id: 'FS_SERVICE_BOT_SLACK_OPEN_REJECT_MODAL_IN_DM', title: 'reject', value: payload_value, style: 'danger' } if show_approval_form?
  end

  def requested_items_button
    { action_id: 'FS_SERVICE_BOT_SLACK_OPEN_REQUESTED_ITEMS_MODAL', title: 'sr_requested_items', value: payload_value } if show_requested_items?
  end

  # --------------------------------------------------------------------------
  # Generic (cross-channel) buttons used by Gchat Welcome/Survey notifications
  # --------------------------------------------------------------------------
  def report_incident_button
    {
      action_id: 'FS_SERVICE_BOT_GCHAT_STATIC_ACTION_REPORT_INCIDENT',
      title: 'report_incident',
      value: { action: 'report_incident' }
    }
  end

  def search_solutions_button
    {
      action_id: 'FS_SERVICE_BOT_GCHAT_STATIC_ACTION_SEARCH_SOLUTIONS',
      title: 'search_solutions',
      value: { action: 'search_solutions' }
    }
  end

  def survey_response_button
    return unless @ticket

    {
      action_id: 'FS_SERVICE_BOT_GCHAT_SURVEY_RESPONSE',
      title: 'survey_response',
      value: payload_value
    }
  end

  def approval_requested_items_button
    { action_id: 'FS_SERVICE_BOT_SLACK_OPEN_REQUESTED_ITEMS_MODAL', title: 'sr_requested_items_with_count', value: payload_value, count: @ticket.requested_catalog_items.size } if show_requested_items?
  end

  def other_details_button
    { action_id: 'FS_SERVICE_BOT_SLACK_APPROVAL_OPEN_OTHER_DETAILS_MODAL', title: 'other_details', value: payload_value} if show_other_details?
  end

  def conversation_change_reply_button
    { action_id: 'FS_SERVICE_BOT_SLACK_OPEN_CHANGE_REPLY_MODAL_IN_DM', title: 'conversation_reply', value: payload_value } if  agent_change_access?(@ticket) || requester_change_access?(@ticket)
  end

  def payload_value
    {}.tap do |output|
      output[:ticket_id] = @ticket.display_id
      output[:approval_id] = @approval.id if @approval.present?
      output[:is_home_tab] = @is_home_tab if @is_home_tab.present?
      output[:approvable_type] = @approval.approvable_type if @approval.present?
      output[:page] = @page if @page.present?
    end
  end
end
