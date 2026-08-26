module Itil::ItilModuleHelper

  PARAMS1 = {:data_hash=>"[{\"condition\": \"created_at\", \"operator\": \"is_greater_than\", \"ff_name\": \"default\", \"value\": \"two_months\"}, {\"condition\": \"owner_id\", \"operator\": \"is_in\", \"ff_name\": \"default\", \"value\": \"0\"}, {\"condition\": \"group_id\", \"operator\": \"is_in\", \"ff_name\": \"default\", \"value\": \"1\"}, {\"condition\": \"status\", \"operator\": \"is_in\", \"ff_name\": \"default\", \"value\": \"2\"}]", 
  :wf_order=>"created_at", :wf_order_type=>"desc", :visibility=>{"visibility"=>"3", "user_id"=>"1", "group_id"=>"1"}}
  PARAMS2 = {:data_hash=>"[{\"condition\": \"created_at\", \"operator\": \"is_greater_than\", \"ff_name\": \"default\", \"value\": \"two_months\"}, {\"condition\": \"owner_id\", \"operator\": \"is_in\", \"ff_name\": \"default\", \"value\": \"0\"}, {\"condition\": \"group_id\", \"operator\": \"is_in\", \"ff_name\": \"default\", \"value\": \"2\"}]", 
  :filter_name=>"Blah", :wf_order=>"created_at", :wf_order_type=>"desc", :visibility=>{"visibility"=>"3", "user_id"=>"1", "group_id"=>"1"}}

  COMPARABLE_KEYS = [:wf_order, :wf_model, :wf_order_type]
  DEFAULT_FILTER = :all

	def create_itil_department(params ={})
		test_department = FactoryBot.build(:itil_department, account_id: params[:account_id] || @account.id)
		test_department.name = params[:name] || Faker::Lorem.characters(number: 30)
		test_department.domain_names = params[:domain_names] || ''
		test_department.workspace_id = params[:workspace_id] if params[:workspace_id].present?
		test_department.save!
		test_department.reload if test_department.id.present?
		test_department
	end

	def create_itil_cab(params ={})
		test_cab = FactoryBot.build(:itil_cab,
			name: params[:name]|| "#{Faker::Lorem.characters(number: 30)}",
			description: params[:description]|| "#{Faker::Lorem.words(number: 10).join(" ")}",
			account_id: @account.id)
		test_cab.save
		test_cab.reload
  end

  def create_cab_agenda
    change_event = FactoryBot.build(:itil_change_event,
                                     account_id: @account.id,
                                     event_type: Itil::ChangeEvent::EVENT_TYPES[:cab_meeting],
                                     reminder_info: {meeting_reminder: { subject: Faker::Lorem.sentence(word_count: 4), description: Faker::Lorem.paragraph }},
                                     criteria: nil,
                                     )
    change_event.save
    change_window = FactoryBot.build(:itil_change_window,
                                      account_id: @account.id,
                                      name: Faker::Lorem.words(number: 10).join(" "),
                                      description: Faker::Lorem.paragraph,
                                      change_event_id: change_event.id,
                                      start_time: Time.zone.now,
                                      end_time: Time.zone.now + 1.hour,
                                      locked: 0,
                                      last_updated_by: @account.users.first.id
    )
    change_window.save
    @requester = add_new_user(@account)
    change = @account.itil_changes.new(FactoryBot.attributes_for(:itil_change, requester_id: @requester.id))
    change.change_window_id = change_window.id
    change.save
    test_cab_agenda = FactoryBot.build(:itil_cab_agenda,
                                        account_id: @account.id,
                                        change_window_id: change_window.id,
                                        change_id: change.id,
                                        comments: Faker::Lorem.words(number: 10).join(" "),
                                        position: 1
    )
    test_cab_agenda.save
    test_cab_agenda
  end

  def create_itil_filter module_type, args
    params = {:filter_name => Faker::Name.name}.merge(args.symbolize_keys!)
    wf_filter = "Itil::Filters::Custom#{module_type.capitalize}Filter".constantize.deserialize_from_params(params)
    params[:visibility]["user_id"] = User.current.id if User.current
    wf_filter.visibility = params[:visibility]
    wf_filter.workspace_id = params[:workspace_id] || Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
    wf_filter.save
    wf_filter
  end

  def check_itil_filter_equality module_type, filter, params
    filter_hash = filter.serialize_to_params
    params_data_hash = JSON.parse params[:data_hash]
    params_data_hash << {"condition"=>"deleted", "operator"=>"is", "value"=>false}
    COMPARABLE_KEYS.each do |key|
      filter_hash[key].should be_eql(params[key])
    end
    filter.data[:data_hash].should be_eql(params_data_hash)
  end

  def create_itil_note(params = {})
    user_id = params[:user_id] #|| User.find_by_email("rachel@freshdesk.com").id
    unless user_id
      user = add_new_user(@account)
      user_id = user.id
    end
    test_note = FactoryBot.build(:itil_note,     :notable_id => params[:notable_id],
                                              :notable_type => params[:notable_type],
                                              :body => params[:body],
                                              :account_id => @account.id,
                                              :user_id => user_id,
                                              :to_emails => params[:to_emails] || []
                              ) 
    test_note.save
    test_note
  end

  def itil_note_create_params(params = {})
    parent = params[:parent_type].demodulize.downcase
    parent_id = params[:parent_id]
    note_params = {   :itil_note => {
            :to_emails => [ Faker::Internet.email ],
            :cc_emails => [ Faker::Internet.email ],
            :body_html => Faker::Lorem.paragraph,
        },          
        :parent_type => params[:parent_type],
        :parent_id => parent_id
    }
    note_params[:id] = params[:id] if params[:id]
    note_params["#{parent}_id"] = parent_id
    note_params
  end

  def create_task(params = {}, build_only = false)
    user_id = params[:user_id]
    unless user_id
      user = add_new_user(@account)
      user_id = user.id
    end
    taskable = Object.const_get(params[:taskable_type]).find_by(id: params[:taskable_id])
    title = params[:title] || Faker::Lorem.sentence
    description = params.key?(:description) ? params[:description] : Faker::Lorem.paragraph
    status = (params[:status] || Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open]).to_i
    due_date = params[:skip_due_date] ? nil : (params[:due_date] || Time.zone.now).utc.iso8601
    task_params = {title: title, description: description, user_id: user_id, status: status, owner_id: params[:owner_id], due_date: due_date, group_id: params[:group_id]}
    task_params[:planned_start_date] = params[:planned_start_date].utc.iso8601 if params[:planned_start_date]
    task_params[:planned_end_date] = params[:planned_end_date].utc.iso8601 if params[:planned_end_date]
    task_params[:planned_effort] = params[:planned_effort] if params[:planned_effort]
    task_params[:sync_wlm] = params[:sync_wlm] if params[:sync_wlm]
    task_params[:taskable_display_id] = params[:taskable_display_id] if params[:taskable_display_id]
    skip_validation = params[:skip_validation] || false
    task_params[:custom_fields] = params[:custom_fields] if params[:custom_fields]
    task_params[:add_to_google] = params[:add_to_google] if params[:add_to_google]
    task_params[:workspace_id] = params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    result = Task::TaskActionService.call(task_params: task_params, parent_obj: taskable, action: :create, skip_validation: skip_validation)
    result.item
  end

  def update_task(task, params = {})
    skip_validation = params.delete(:skip_validation)
    result = Task::TaskActionService.call(task_params: params, item: task, parent_obj: task.taskable, action: :update, skip_validation: skip_validation)
    result.item
  end

def create_itil_task(params = {}, build_only = false)
    user_id = params[:user_id] #|| User.find_by_email("rachel@freshdesk.com").id
    unless user_id
      user = add_new_user(@account)
      user_id = user.id
    end
    description = params.key?(:description) ? params[:description] : Faker::Lorem.paragraph
    task = FactoryBot.build(:itil_task,      taskable_id: params[:taskable_id],
                                              taskable_type: params[:taskable_type],
                                              title: params[:title] || Faker::Lorem.sentence,
                                              description: description,
                                              account_id: @account.id,
                                              user_id: user_id,
                                              status: params[:status] || Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
                                              owner_id: params[:owner_id],
                                              due_date: params[:due_date] || Time.zone.now,
                                              group_id: params[:group_id],
                                              start_date: params[:start_date],
                                              planned_start_date: params[:planned_start_date],
                                              planned_end_date: params[:planned_end_date],
                                              planned_effort: params[:planned_effort],
                                              sync_wlm: params[:sync_wlm]
                              )
    task.taskable_display_id = params[:taskable_display_id]
    task.set_ola_policy(true)
    task.save(validate: false) unless build_only
    task
  end

  def create_project(start_date = nil, end_date = nil)
    current_time = Time.zone.now.to_fs(:db)
    start_date ||= Time.zone.now.beginning_of_day.to_fs(:db)
    end_date ||= (Time.zone.now + 6.month).end_of_day.to_fs(:db)
    project_data = {:title => "Project for Task #{Time.now.to_i}", :description => "Project for Task #{Time.now.to_i}"}
    ActiveRecord::Base.connection.insert("insert into projects(title, description, status, priority, user_id, owner_id, account_id, start_date, end_date, created_at, updated_at) VALUES ('#{project_data[:title]}', '#{project_data[:description]}', #{ProjectConstants::STATUS_BY_TOKEN[:progress]}, #{ProjectConstants::PRIORITY_BY_TOKEN[:high]}, #{@agent.id}, #{@agent.id}, #{@account.id}, '#{start_date}', '#{end_date}', '#{current_time}', '#{current_time}')")
    project = ActiveRecord::Base.connection.exec_query("SELECT * FROM projects WHERE title = '#{project_data[:title]}' and account_id= #{@account.id} and deleted = false").first
  end

  def create_project_task(params={}, project)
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
                                          root_id: params[:root_id],
                                          planned_start_date: params[:planned_start_date],
                                          planned_end_date: params[:planned_end_date],
                                          planned_effort: params[:planned_effort],
                                          sync_wlm: params[:sync_wlm]

                              )
    task.save
    task
  end

  def create_activity user, notable_id, notable_type, data, desc
    activity = @account.activities.build(:notable_type => notable_type, :description => "#{desc}.long", 
    :short_descr => "#{desc}.short", :user => user, :activity_data => data)
    activity.notable_id = notable_id
    activity.save
  end

  def populate_project
    project = create_project
    project.symbolize_keys!
    task = create_project_task({:user_id => @agent.id}, project)
    sub_task = create_project_task({:user_id => @agent.id, :parent_id => task.id, :root_id => task.id}, project)

    # create project & task activity
    create_activity(@agent, project[:id], "Project", {"title" => "#{project[:title]} (#PRJ-#{project[:display_id]})", "path" => "/projects/#{project[:display_id]}", "name" => project[:title]}, "activities.projects.new_project")
    create_activity(@agent, project[:id], "Project", {"type" => "task", "mod" => "Project", "path" => "/projects/#{project[:display_id]}", "title" => "#{project[:title]} (#PRJ-#{project[:display_id]})", "task_name" => task.title}, "activities.projects.task.initial")
    create_activity(@agent, task.id, "Itil::ItTask", {"type" => "sub task", "mod" => "task","title" => "#{task.title} (#TASK-#{task.display_id})", "path" => "/projects/#{project[:display_id]}/tasks/#{task.id}", "task_name" => sub_task.title}, "activities.projects.task.initial")

  end

  def create_task_comment params={}
    current_time = Time.zone.now.to_fs(:db)
    comment = params[:comment] || "Task comment #{Time.now.to_i}"

    ActiveRecord::Base.connection.insert("insert into task_comments(task_id, comment, user_id, account_id, created_at, updated_at) VALUES ('#{params[:task_id]}', '#{comment}', #{params[:user_id]}, #{@account.id}, '#{current_time}', '#{current_time}')") 
  end

  def change_project_state project_id, archived
    ActiveRecord::Base.connection.execute("update projects set deleted = #{archived} where account_id=#{@account.id} and id=#{project_id}")
  end

  def create_or_update_task_params(api = false, options = {})
    {
      :title => Faker::Lorem.sentence,
      :description => Faker::Lorem.paragraph,
      :user_id => @agent.id,
      :group_id => create_group(@account).id,
      :owner_id => "",
      :status => 1,
      :due_by_date => (Time.now+1.days).strftime("%d-%m-%Y"),
      :due_by_time => "5:00pm",
      :notify_before => api ? "never" : "0"
    }.merge!(options)
  end

  def create_integration_task(task, params)
    integration_task_object = task.send("create_#{params[:integration_type]}_task")
    integration_task_object.integration_type = Integrations::IntegrationTask::INTEGRATION_TYPE[(params[:integration_type].to_s.singularize).to_sym]
    integration_task_object.integration_task_id = Random.new.rand(100)
    integration_task_object.save!
    integration_task_object
  end

	def generate_itil_ticket(params = {})
		helpdesk_ticket = params[:ticket] || create_ticket
		itil_ticket = helpdesk_ticket.build_itil_ticket(
			:problem_id => params[:problem_id], 
			:change_id => params[:change_id], 
			:change_cause_id => params[:change_cause_id],
       :project_id => params[:project_id],
			:requested_for => helpdesk_ticket.requester_id)
		itil_ticket.save!
		itil_ticket
  end

  def create_time_sheet(params = {})
    user_id = params[:user_id]
    unless user_id
      user = add_new_user(@account)
      user_id = user.id
    end
    time_sheet = FactoryBot.build(:itil_time_sheet, user_id: user_id,
                                   workable_id: params[:workable_id],
                                   workable_type: params[:workable_type],
                                   note: params[:note],
                                   account_id: @account.id)
    time_sheet.save
    time_sheet
  end

  def tabs_response(item)
    [].tap do |data|
      data << { name: 'devops' } if item.class.name.eql?('Itil::Change') && @account.devops_platform_enabled?
      data << { name: 'notes', count: item.conversation_count }
      data << { name: 'tasks', count: item.itil_tasks.size }
      data << { name: 'assets', count: item.config_items.size } if @account.features_included?(:cmdb) && !@account.itam_powered_from_device42?
      data << { name: 'inventory_and_services', count: item.cmdb_requests.size } if @account.features_included?(:cmdb) && @account.itam_powered_from_device42?
      associations_count, assoc_modules = safe_send("#{item.class.name.demodulize.downcase}_associations_count", item)
      data << { name: 'associations', count: associations_count, associated_modules: assoc_modules }
      data << { name: 'activity' }
      data << { name: 'approvals', count: item.approvals.size } if item.class.name.eql?('Itil::Change')
      data << { name: 'impacted_services', count: item.cmdb_impacted_service_requests.size } if item.class.name.eql?('Itil::Change') && @account.features_included?(:cmdb) && !@account.itam_powered_from_device42?
    end
  end

  def create_cab(account, name, description)
    cab = account.cabs.build(name: name, description: description)
    cab.save!
    return cab
  end

  def add_member_to_cab(cab, user_id)
    cab.agent_groups.build(user_id: user_id)
    cab.save!
  end

  def create_task_dependency(taskable, dependency_type)
    task_dependency = Itil::ItTaskDependency.find_or_initialize_by(taskable: taskable)
    task_dependency.dependency_type = dependency_type
    task_dependency.save
  end
end
