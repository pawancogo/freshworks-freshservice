# frozen_string_literal: true
['task_helper.rb'].each { |file| require "#{Rails.root}/spec/support/#{file}" }
module ProblemTaskTestHelper
  def create_problem_task(params = {})
    taskable = Itil::Problem.find_by(id: params[:problem_id])
    task_params = build_problem_task_params(params)
    Task::TaskActionService.call(task_params: task_params, parent_obj: taskable, action: :create).item
  end

  private

  def build_problem_task_params(params)
    task_params = {
      owner_id: params[:owner_id],
      due_date: Time.now.utc.iso8601,
      title: params[:title] || Faker::Lorem.sentence(word_count: 4),
      description: params[:description] || Faker::Lorem.paragraph
    }
    task_params[:workspace_id] = params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    task_params[:status] = params[:status] || Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open]
    task_params[:group_id] = params[:group_id] if params[:group_id]
    task_params
  end

  def task_pattern(expected_output = {}, task)
    return nil if expected_output[:body].blank?
    {
        task:{
            id: task.id,
            description: task.description,
            owner_id: expected_output[:owner_id] || task.owner_id,
            created_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
            updated_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$}
        }
    }
  end

  def create_custom_fields
    delete_custom_fields
    create_custom_field(:string, {column_name: 'gf_blob01', name: 'cf_custom_text' })
    create_custom_field(:text, { column_name: 'gf_blob15', name: 'cf_custom_paragraph' })
    create_custom_field(:bigint, { column_name: 'gf_bigint01', name: 'cf_custom_number' })
    create_custom_field(:date, { column_name: 'gf_date01', name: 'cf_custom_date' })
    create_custom_field(:decimal, { column_name: 'gf_decimal01', name: 'cf_custom_decimal' })
    create_custom_field(:boolean, { column_name: 'gf_boolean01', name: 'cf_custom_checkbox' })
    create_custom_field(:dropdown, { column_name: 'gf_number01', name: 'cf_custom_dropdown', choices: [{ id: '1', position: 1, value: 'Option 1' }, { id: '2', position: 2, value: 'Option 2' }] })
    clear_task_custom_field_caches(:problem)
  end
end
