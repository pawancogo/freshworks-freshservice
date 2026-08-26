# frozen_string_literal: true
['task_helper.rb'].each { |file| require "#{Rails.root}/spec/support/#{file}" }
module Ticket::TicketTaskTestHelper
  def create_ticket_task(params = {})
    taskable = Helpdesk::Ticket.find_by(id: params[:ticket_id])
    task_params = {owner_id: params[:owner_id], due_date: (DateTime.now + 1.day).utc.iso8601, title: params[:title] || params[:subject] || Faker::Lorem.sentence(word_count: 4), description: params[:description] || Faker::Lorem.paragraph}
    task_params[:status] = params[:status] || Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open]
    task_params[:group_id] = params[:group_id] if params[:group_id]
    task_params[:workspace_id] = params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    skip_validation = params[:skip_validation] || false
    Task::TaskActionService.call(task_params: task_params, parent_obj: taskable, action: :create, skip_validation: skip_validation).item
  end

  def task_public_summary_pattern(task)
    {
      task: {
        id: task.display_id,
        agent_id: task.owner_id,
        status: task.status,
        due_date: task.due_date.utc.iso8601,
        notify_before: task.notify_before,
        title: task.title,
        description: task.description,
        created_at: task.created_at.utc.iso8601,
        updated_at: task.updated_at.utc.iso8601,
        closed_at: task.closed_at && task.closed_at.iso8601,
        group_id: task.group_id,
        custom_fields: task.custom_fields,
        deleted: task.deleted,
        planned_effort: task.planned_effort,
        planned_start_date: task.planned_start_date,
        planned_end_date: task.planned_end_date,
        workspace_id: Workspace.primary_workspace.display_id.to_i,
        stack_rank: task.stack_rank
      }
    }
  end

  def task_private_index_pattern(task, owner = nil)
    resp = {
      id: task.display_id,
      status: task.status,
      due_date: task.due_date,
      title: task.title,
      created_at: task.created_at && task.created_at.iso8601,
      closed_at: task.closed_at && task.closed_at.iso8601,
      group_id: task.group_id,
      owner_id: owner && owner.id,
      human_display_id: task.human_display_id,
      planned_effort: task.planned_effort,
      planned_start_date: task.planned_start_date,
      planned_end_date: task.planned_end_date,
      workspace_id: Workspace.primary_workspace.display_id.to_i
    }
    resp.merge!(agent_info(owner))
    resp.merge!(add_to_google: task.added_to_google_calendar?) if google_calendar_installed?
    resp
  end

  def task_private_show_pattern(task, owner = nil, group = nil)
    resp = {
      task: {
        id: task.display_id,
        status: task.status,
        due_date: task.due_date && task.due_date.iso8601,
        title: task.title,
        created_at: task.created_at && task.created_at.iso8601,
        updated_at: task.updated_at && task.updated_at.iso8601,
        closed_at: task.closed_at && task.closed_at.iso8601,
        group_id: task.group_id,
        human_display_id: task.human_display_id,
        taskable_type: task.taskable_type,
        taskable_display_id: task.taskable_display_id,
        ticket_id: task.taskable_id,
        owner_id: owner && owner.id,
        notify_before: task.notify_before,
        description: task.description,
        custom_fields: task.custom_fields,
        deleted: task.deleted,
        user_id: task.user_id,
        workspace_id: Workspace.primary_workspace.display_id.to_i,
        stack_rank: task.stack_rank,
        task_due_status: task.task_due_status,
        planned_effort: task.planned_effort,
        planned_start_date: task.planned_start_date,
        planned_end_date: task.planned_end_date
      }
    }
    resp[:task].merge!({is_editable: task.editable?(User.current.memoised_agent_group_ids)})
    resp[:task].merge!(owner_info(owner))
    resp[:task].merge!(group_info(group))
    resp[:task].merge!(add_to_google: task.added_to_google_calendar?) if google_calendar_installed?
    resp[:task].merge!(workspace_id: task.workspace_id)
    resp[:task].merge!(status_ola_timer: task.status_ola_timer)
    resp[:task].merge!(status_name: task.translated_status_name)
    resp[:task].merge!(ola_stopped_at: task.ola_timer_stopped_at)
    resp
  end

  def invalid_response(field_name, message = 'Unexpected/invalid field in request', code = 'invalid_field')
    {
      "description" => "Validation failed",
      "errors" => [
        {
          "field" => field_name,
          "message" => message,
          "code" => code
        }
      ]
    }
  end

  def invalid_agent_id_response(field_name, message = 'Not a valid Agent ID', code = 'invalid_value')
    {
      'description' => 'Validation failed',
      'errors' => [
        {
          'field' => field_name,
          'message' => message,
          'code' => code
        }
      ]
    }
  end

  def invalid_agent_id_and_group_id_response(field_name, message = 'Not a valid agent-group combination', code = 'invalid_value')
    {
      'description' => 'Validation failed',
      'errors' => [
        {
          'field' => field_name,
          'message' => message,
          'code' => code
        }
      ]
    }
  end

  def invalid_group_id_response(field_name = 'group_id', message = 'Not a valid Group ID.', code = 'invalid_value')
    {
      'description' => 'Validation failed',
      'errors' => [
        {
          'field' => field_name,
          'message' => message,
          'code' => code
        }
      ]
    }
  end

  private

  def owner_info(owner)
    if owner
      { agent: { id: owner.id, name: owner.name, avatar_url: owner.avatar_url } }
    else
      { agent: {} }
    end
  end

  def group_info(group)
    if group
      { "group" => { "id" => group.id, "name" => group.name } }
    else
      { "group" => {} }
    end
  end

  def google_calendar_installed?
    application = Integrations::Application.find_by(name: Itil::ItTask::GOOGLE_CALENDAR_APP_NAME)
    Account.current.installed_applications.find_by(application_id: application).present?
  end
end
