['task_helper.rb'].each { |file| require "#{Rails.root}/spec/support/#{file}" }
module Change::ChangeTaskTestHelper

  def create_change_task(params={})
    taskable = Itil::Change.find_by(id: params[:change_id])
    task_params = {owner_id: params[:owner_id], due_date: (DateTime.now + 1.day).utc.iso8601, title: params[:title] || Faker::Lorem.sentence(word_count: 4), description: params[:description] || Faker::Lorem.paragraph}
    task_params[:status] = params[:status] || Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open]
    task_params[:workspace_id] = params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    skip_validation = params[:skip_validation] || false
    Task::TaskActionService.call(task_params: task_params, parent_obj: taskable, action: :create, skip_validation: skip_validation).item
  end

  def task_pattern(expected_output = {}, task)
    return nil unless expected_output[:body].present?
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
end
