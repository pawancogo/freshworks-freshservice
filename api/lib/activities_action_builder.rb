# frozen_string_literal: true
class ActivitiesActionBuilder
  include ApplicationHelper

  def initialize(action, activity_data, activity_name, translation_cache = {})
    @action = action
    @activity_data = activity_data
    @activity_name = activity_name
    @translations = translation_cache
  end

  def call
    safe_send(action) if action.present? && respond_to?(action, true)
  end

  private

  attr_reader :action, :activity_data, :activity_name

  # Using this to retrieve the requried data from eval_args in activity_data and to avoid errors due to data mismatch.
  def fetch_eval_args(tree_order, array_index = nil)
    tree_hash_value = activity_data.dig(*tree_order)
    return tree_hash_value if tree_hash_value.nil? || array_index.nil? || !tree_hash_value.is_a?(Array)
    tree_hash_value[array_index]
  end

  # Common Methods

  def group
    # activit_data would be null in case of group assigned to none
    result = activity_data['group_name'].blank? ? { group_name: nil } : { group_name: activity_data['group_name'] }
    # Include task information for task group activities
    result.merge!(itil_comment_content) if activity_name == 'task_group_change'
    result
  end

  def department
    { department_name: activity_data['name'], msp_enabled: Account.current.features_included?(:msp_plugin) }
  end

  def responder_id
    return { responder: { id: nil } } if %w(assigned_to_nobody assigned_to_none).any? { |s| activity_name.include?(s) }
    responder = fetch_eval_args(%w(eval_args responder_path), 1)
    responder = {} unless responder.is_a?(Hash)
    { responder: { id: responder['id'], data: responder['name'], reassigned: activity_name.include?('reassigned') } }
  end

  def timesheet_new
    { timesheet: { new_sheet: true } }
  end

  def logged_user
    responder = fetch_eval_args(%w(eval_args responder_path), 1)
    responder = {} unless responder.is_a?(Hash)
    { responder: { id: responder['id'], data: responder['name'] } }
  end

  def itil_comment_content
    content = fetch_eval_args(%w(eval_args itil_comment_path), 1)
    content.is_a?(Hash) ? content : {}
  end

  # Ticket Methods

  def due_by
    due_by_date = fetch_eval_args(%w(eval_args due_date_updated), 1)
    due_by_method = fetch_eval_args(%w(eval_args due_date_updated), 0)
    return {} if !due_by_method.respond_to?(:to_sym)
    { due_by: send(due_by_method.to_sym, due_by_date) }
  end

  def timesheet_timer_started
    { timesheet: { new_sheet: false, timer_running: true } }
  end

  def timesheet_timer_stopped
    { timesheet: { new_sheet: false, timer_running: false } }
  end

  def conversation_out_email
    conv_path = fetch_eval_args(%w(eval_args reply_path), 1)
    id = conv_path.is_a?(Hash) ? conv_path['comment_id'] : nil
    { note: { id: id, source: 'email', incoming: false, private: nil, to_emails: nil } }
  end

  def conversation_out_email_private
    conv_path = fetch_eval_args(%w(eval_args fwd_path), 1)
    id = conv_path.is_a?(Hash) ? conv_path['comment_id'] : nil
    { note: { id: id, source: 'email', incoming: false, private: true, to_emails: activity_data['to_emails'] } }
  end

  def conversation_out_email_private_note_fwd
    conv_path = fetch_eval_args(%w(eval_args note_fwd_path), 1)
    id = conv_path.is_a?(Hash) ? conv_path['comment_id'] : nil
    { note: { id: id, source: 'forward', incoming: false, private: true, to_emails: activity_data['to_emails'] } }
  end

  def conversation_out_email_private_note_reply
    conv_path = fetch_eval_args(%w(eval_args note_reply_path), 1)
    id = conv_path.is_a?(Hash) ? conv_path['comment_id'] : nil
    { note: { id: id, source: 'reply', incoming: false, private: true, to_emails: activity_data['to_emails'] } }
  end

  def conversation_in_email
    conv_path = fetch_eval_args(%w(eval_args email_response_path), 1)
    id = conv_path.is_a?(Hash) ? conv_path['comment_id'] : nil
    { note: { id: id, source: 'email', incoming: true } }
  end

  def conversation_note
    conv_path = fetch_eval_args(%w(eval_args comment_path), 1)
    id = conv_path.is_a?(Hash) ? conv_path['comment_id'] : nil
    { note: { id: id, source: nil, incoming: nil } }
  end

  def conversation_cssurvey
    conv_path = fetch_eval_args(%w(eval_args cssurvey_path), 1)
    id = conv_path.is_a?(Hash) ? conv_path['comment_id'] : nil
    { note: { id: id, source: 'feedback', incoming: true } }
  end

  def ticket_merge_target
    target_ticket = fetch_eval_args(%w(eval_args merge_ticket_path), 1)
    target_ticket = {} unless target_ticket.is_a?(Hash)
    { target_ticket_id: target_ticket['ticket_id'], title: target_ticket['subject'] }
  end

  def ticket_split_source
    source_ticket = fetch_eval_args(%w(eval_args split_ticket_path), 1)
    source_ticket = {} unless source_ticket.is_a?(Hash)
    { source_ticket_id: source_ticket['ticket_id'], title: source_ticket['subject'] }
  end

  # Change Methods

  def date_change
    key = activity_name.split('change_planned_').last.chomp('_change')
    date_method = fetch_eval_args(['eval_args', key], 0)
    date_args = fetch_eval_args(['eval_args', key], 1)
    value = (date_args.zero? || !date_method.respond_to?(:to_sym)) ? nil : send(date_method, date_args)
    { key.to_sym => value }
  end

  # Task Methods

  def itil_task_assignment
    responder_id.merge(itil_comment_content)
  end

  def itil_task_due_date
    { due_date: activity_data['due_date'] }.merge(itil_comment_content)
  end

  def itil_task_status
    { status_name: activity_data['status_name'] }.merge(itil_comment_content)
  end

  def itil_task_planned_attrs
    attr_key = activity_name.split('task_').last.chomp('_change')
    { attr_key.to_sym => activity_data[attr_key] }.merge(itil_comment_content)
  end

  # Contract Methods

  def delegatee
    delegator = fetch_eval_args(%w(eval_args delegator_name), 1)
    id = delegator.is_a?(Hash) ? delegator['delegator_id'] : nil
    delegator_name = Account.current.users.find_by(id: id)&.name
    { title: activity_data['title'], status: activity_data['status'], type: activity_data['type'], delegator_name: delegator_name }
  end

  # Config Item Methods

  def ci_state
    ci_path.merge(asset_state: activity_data['asset_state'])
  end

  def ci_path
    path = fetch_eval_args(%w(eval_args ci_path), 1)
    config_item.merge(ci_path: path)
  end

  def ci_department
    return config_item.merge(department: nil, msp_enabled: Account.current.features_included?(:msp_plugin)) if activity_name.include?('assigned_to_none')
    department = itil_comment_content
    config_item.merge(department: { id: department['parent_id'], name: department['comment_type'] })
  end

  def ci_group
    return config_item.merge(group: nil) if activity_name.include?('assigned_to_none')
    group = itil_comment_content
    config_item.merge(group: { id: group['parent_id'], name: group['comment_type'] })
  end

  def ci_responder
    config_item.merge(responder_id)
  end

  def config_item
    { path: activity_data['path'], title: activity_data['title'] }
  end
  alias :project :config_item

  # Project Methods

  def project_date
    date = activity_data['eval_args']&.first
    date_hash = (date.is_a?(Array) && date[1].is_a?(Array) && date[1][0].respond_to?(:to_sym)) ? { date[0] => send(date[1][0].to_sym, date[1][1]) } : {}
    project.merge(date_hash)
  end

  def project_responder
    responder = fetch_eval_args(%w(eval_args user_name), 1)
    responder = {} unless responder.is_a?(Hash)
    project.merge(responder: { id: responder['id'], data: responder['name'] })
  end

  def project_responder_noun
    project_responder.merge(noun: activity_data['noun'])
  end

  def project_timesheet
    date = activity_data['eval_args']&.first
    responder = fetch_eval_args(%w(eval_args user_name), 1)
    responder = {} unless responder.is_a?(Hash)
    date_hash = (date.is_a?(Array) && date[1].is_a?(Array) && date[1][0].respond_to?(:to_sym)) ? { date[0] => send(date[1][0].to_sym, date[1][1]) } : {}
    responder_hash = { responder: { id: responder['id'], data: responder['name'] } }
    date_hash.merge(responder_hash)
  end

  def project_timesheet_info
    project.merge(project_timesheet).merge(info: activity_data['info'])
  end

  def project_timesheet_noun
    project_timesheet.merge(noun: activity_data['noun'])
  end

  def project_timesheet_spent
    { time_spent: activity_data['time_spent'] }
  end

  # Workload Methods

  def planned_start_date
    { planned_start_date: get_formatted_date('planned_start_date') }
  end

  def planned_end_date
    { planned_end_date: get_formatted_date('planned_end_date') }
  end

  def planned_effort
    { planned_effort: activity_data['planned_effort'] }
  end

  def get_formatted_date(attr_name)
    date_value = fetch_eval_args(['eval_args', attr_name], 1)
    date_method = fetch_eval_args(['eval_args', attr_name], 0)
    return {} if !date_method.respond_to?(:to_sym)
    formatted_date = (date_value == 0) ? nil : send(date_method.to_sym, date_value)
    formatted_date
  end
end
