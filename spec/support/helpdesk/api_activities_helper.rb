# frozen_string_literal: true
module ApiActivitiesHelper
  DISPLAY_ID_NOTABLES = %w(Helpdesk::Ticket Itil::Change Itil::Problem Itil::Release Cmdb::Contract Cmdb::ConfigItem Itil::ItTask)
  TITLE_IN_DATA_TYPE = %w(Project Itil::ItTask)

  def last_activity
    @account.activities.last
  end

  def get_activity_pattern(activity, user, type, content = {})
    {
      'id' => activity.id,
      'object_id' => object_identifier(activity),
      'object_type' => activity.notable_type,
      'title' => get_title(activity),
      'performer' => performer_type(user),
      'performed_at' => Time.at(activity.created_at.to_i).utc.iso8601,
      'actions' => [ { 'type' => type, 'content' => content } ]
    }
  end

  def object_identifier(activity)
    case activity.notable_type
    when *DISPLAY_ID_NOTABLES
      activity.notable&.display_id
    else
      activity.notable_id
    end
  end

  def get_title(activity)
    return activity.activity_data['title'] if TITLE_IN_DATA_TYPE.include?(activity.notable_type) || activity.notable.nil?
    h(activity.notable)
  end

  def performer_type(user)
    {
      'type' => 'user',
      'performer_type' => performing_user(user)
    }
  end

  def performing_user(user)
    {
      'id' => user.id,
      'name' => user.name,
      'avatar' => user.avatar_url_with_expiry(:thumb, nil, 7.days.to_i),
      'is_agent' => user.agent?,
      'deleted' => user.deleted,
      'job_title' => user.job_title || nil,
      'belongs_to_workspace_ids' => user.belongs_to_workspace_ids
    }.merge(
      User.current.privilege?(:view_contacts) ? { 'email' => user.email, 'phone' => user.phone || nil,
      'mobile' => user.mobile || nil } : {'phone' => user.phone || nil,
      'mobile' => user.mobile || nil}
    )
  end

  def create_announcement
    announcement = FactoryBot.create(:announcement, user_id: User.current.id)
    FactoryBot.create(:post, user: announcement.user, topic: announcement, body_html: Faker::Lorem.paragraph)
  end

  def create_task(params = {}, build_only = false)
    user = params[:user]
    unless user
      user = add_new_user(@account)
    end
    task = FactoryBot.build(:itil_task,  taskable: params[:taskable],
                                          title: params[:title] || Faker::Lorem.sentence,
                                          description: params[:description] || Faker::Lorem.paragraph,
                                          account_id: @account.id,
                                          user: user,
                                          status: params[:status] || Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
                                          owner: params[:owner],
                                          due_date: params[:due_date] || Time.zone.now,
                                          group_id: params[:group_id],
                                          start_date: params[:start_date]
                              )
    task.save(validate: false) unless build_only
    task
  end

  def create_project(start_date = nil, end_date = nil)
    current_time = Time.zone.now.to_fs(:db)
    start_date ||= Time.zone.now.beginning_of_day.to_fs(:db)
    end_date ||= (Time.zone.now + 6.month).end_of_day.to_fs(:db)
    project_data = {title: "Project for Task #{Time.now.to_i}", description: "Project for Task #{Time.now.to_i}"}
    ActiveRecord::Base.connection.insert("insert into projects(title, description, status, priority, user_id, owner_id, account_id, start_date, end_date, created_at, updated_at) VALUES ('#{project_data[:title]}', '#{project_data[:description]}', #{ProjectConstants::STATUS_BY_TOKEN[:progress]}, #{ProjectConstants::PRIORITY_BY_TOKEN[:high]}, #{@agent.id}, #{@agent.id}, #{@account.id}, '#{start_date}', '#{end_date}', '#{current_time}', '#{current_time}')")
    ActiveRecord::Base.connection.exec_query("SELECT * FROM projects WHERE title = '#{project_data[:title]}' and account_id= #{@account.id} and deleted = false").first
  end

  def create_project_task(params = {}, project)
    task = FactoryBot.build(:itil_task, taskable_id: project[:id],
                                          taskable_type: "Project",
                                          title: params[:title] || Faker::Lorem.sentence,
                                          description: params[:description] || Faker::Lorem.paragraph,
                                          account_id: @account.id,
                                          user_id: params[:user_id],
                                          status: params[:status] || Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
                                          owner_id: params[:owner_id],
                                          due_date: params[:due_date] || Time.zone.now,
                                          start_date: params[:start_date],
                                          taskable_display_id: project[:display_id],
                                          parent_id: params[:parent_id],
                                          root_id: params[:root_id]
                              )
    task.save
    task
  end

  def create_project_activity(project, description, activity_data, user = @agent)
    current_time = Time.zone.now.to_fs(:db)
    project.deep_symbolize_keys!
    ActiveRecord::Base.connection.insert("insert into helpdesk_activities(description, notable_id, notable_type, user_id, short_descr, account_id, activity_data, created_at, updated_at) VALUES ('#{description}', #{project[:id]}, 'Project', #{user.id}, '#{description}', #{@account.id}, '#{activity_data}', '#{current_time}', '#{current_time}')")
  end

  def formatted_dueby_for_activity(time_in_seconds)
    "#{formated_date(Time.zone.at(time_in_seconds).utc)}".gsub(' at', ',')
  end

  def task_assignment_activity_data(responder, ticket, task)
    { 'eval_args' => { 'responder_path' => ['responder_path', { "id" => responder.id, "name" => responder.name } ], 'itil_comment_path' =>
      ['itil_comment_path', { 'parent_id' => ticket.display_id, 'comment_id' => task.id, 'parent_type' => 'Helpdesk::Ticket',
      'comment_type' => 'task', 'task_name' => task.title, 'task_id' => "TSK-#{task.display_id}" } ] } }
  end

  def contract_delegatee_activity_data(delegatee, contract)
    { 'title' => "#{contract.name} (##{contract.contract_id})", 'status' => 'Active', 'type' => 'contract', 'eval_args' => { 'delegator_name' =>
      ['delegator_name', { 'delegator_id' => delegatee.id } ] } }
  end

  def ci_state_activity_data(ci_one, ci_two = nil)
    ci_two = ci_one unless ci_two
    { 'eval_args' => { 'ci_path' => ['ci_path', { 'display_id' => ci_two&.display_id, 'id' => ci_two&.id, 'name' => "'#{ci_two&.name} (#Asset-#{ci_two&.display_id})'" }] },
      'path' => "/cmdb/items/#{ci_one.display_id}", 'title' => "'#{ci_one.name} (#Asset-#{ci_one.display_id})'", 'asset_state' => 'In Use' }
  end
end
