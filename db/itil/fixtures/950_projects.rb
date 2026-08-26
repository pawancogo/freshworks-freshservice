account = Account.current
user = account.all_users.where(email: account.system_user_email).first
user.make_current
Time.zone = User.current ? User.current.time_zone : (Account.current ? Account.current.time_zone : Time.zone)

current_time = Time.zone.now.to_fs(:db)
start_date = Time.zone.now.beginning_of_day.to_fs(:db)
end_date = (Time.zone.now + 6.month).end_of_day.to_fs(:db)

project_data = { 	:title => 'Intranet Site Development', 
					:description => 'Build an intranet website with employment policies, discussion workplace, blogs, announcement feed, meeting room availability, document sharing, employee profiles and advanced search for better access to information and effective collaboration among employees',
					:description_html => '<div> Build an intranet website with employment policies, discussion workplace, blogs, announcement feed, meeting room availability, document sharing, employee profiles and advanced search for better access to information and effective collaboration among employees </div>'
}

def self.task_data
	current_time = Time.zone.now

	[	
		{ title: "Gather/Validate Requirements",:start_date => "#{current_time}", :due_date => "#{current_time + 20.day}", :children => [
			{ title: "Conduct Employee Survey",:start_date => "#{current_time}", :due_date => "#{current_time + 12.day}", :children => [
				{ 	title: "Research on employee surveys", :start_date => "#{current_time}", :due_date => "#{current_time + 3.day}" },
				{ 	title: "Draft survey Questions", :start_date => "#{current_time + 4.day}", :due_date => "#{current_time + 6.day}" },
				{ 	title: "Email employees", :start_date => "#{current_time + 7.day}", :due_date => "#{current_time + 9.day}" },
				{ 	title: "Analyze and document survey results", :start_date => "#{current_time + 10.day}", :due_date => "#{current_time + 12.day}" }
				]
			},
			{ title: "Industry analysis and research on Intranet sites",:start_date => "#{current_time}", :due_date => "#{current_time + 15.day}" },
			{ title: "List down prerequisites",:start_date => "#{current_time + 16.day}", :due_date => "#{current_time + 20.day}" }
			]
		},
		{ title: "Review Requirements Document",:start_date => "#{current_time + 21.day}", :due_date => "#{current_time + 1.month}" , :children => [
			{ title: "Feedback session with team", :start_date => "#{current_time + 21.day}", :due_date => "#{current_time + 26.day}" },
			{ title: "Sign-off requirements document", :start_date => "#{current_time + 1.month - 5.day}" , :due_date => "#{current_time + 1.month}" }
			]
		},
		{ title: "Design and develop wireframes for web pages",:start_date => "#{current_time + 1.month}", :due_date => "#{current_time + 2.month}" , :children => [
			{ title: "Design review", :start_date => "#{current_time + 2.month - 3.day}", :due_date => "#{current_time + 2.month}" }
			]
		},
		{ title: "Development", :start_date => "#{current_time + 2.month + 1.day}", :due_date => "#{current_time + 4.month}" },
		{ title: "Quality Assurance Testing", :start_date => "#{current_time + 4.month + 1.day}", :due_date => "#{current_time + 5.month}" },
		{ title: "Perform Security Testing", :start_date => "#{current_time + 5.month + 1.day}", :due_date => "#{current_time + 5.month + 15.days}" },
		{ title: "Intranet Site Launch", :start_date => "#{current_time + 5.month + 16.day}", :due_date => "#{current_time + 5.month + 20.day}" },
		{ title: "Organize a training session for employees", :start_date => "#{current_time + 6.month - 2.day}", :due_date => "#{current_time + 6.month}" }
	]
end

def self.create_tasks account, user, project
	task_data.each do |task|
		create_tasks_with_children(account,user,task,project)
	end
end

def self.create_tasks_with_children account,user,task, project, parent_task=nil, level=0, root_id=nil, parent_id=nil
	task_data = {:user_id => user.id, :title => task[:title], :taskable_id => project[:id], :start_date => task[:start_date], :due_date => task[:due_date], :root_id => root_id, :parent_id => parent_id}
	t = create_task(account,user,project,level,task_data, parent_task)
	
	if task[:children]
		if level == 0
			root_id = t.id
			parent_id = t.id
		else
			parent_id = t.id 
		end

		task[:children].each do |child|
			create_tasks_with_children(account,user,child, project, t, level+1, root_id, parent_id) 
		end
	end
end


def self.create_task account, user, project, level, args, parent_task
	task = account.itil_tasks.find_by(title: args[:title]) || Itil::ItTask.seed(:account_id, :title) do |s|
			s.user_id = user.id
			s.account_id = account.id
			s.start_date = args[:start_date]
			s.due_date = args[:due_date]
			s.status = Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open]
			s.title = args[:title]
			s.description = args[:description]
			s.notify_before = 0
			s.taskable_type = "Project"
			s.taskable_id = args[:taskable_id]
			s.taskable_display_id = project[:display_id]
			s.start_date = args[:start_date]
			s.root_id = args[:root_id]
			s.parent_id = args[:parent_id]
	end
	task.reload
	return task
end

def self.create_associations account, user, project
begin
ticket = account.tickets.new(:subject => "Where can I find more information about employee health benefits?",
:email => user.email, :status => ::Ticket::TicketField::TicketStatus::OPEN,
:source => TicketConstants::SOURCE_KEYS_BY_TOKEN[:portal], :priority => TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
:ticket_type => "Incident", :cc_email => Helpdesk::Ticket.default_cc_hash)
ticket.save!
if ticket && ticket.itil_ticket
	ticket.itil_ticket.project_id = project[:id]
	ticket.itil_ticket.project = project
	ticket.itil_ticket.save!
end

change = Itil::Change.seed(:account_id, :subject) do |s|
  s.account_id = account.id
  s.requester_id = user.id
  s.subject = "Upgrade Web Server"
  s.status = Itil::ChangeConstants::OPEN
  s.priority = Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:low]
  s.impact = Itil::ChangeConstants::IMPACT_KEYS_BY_TOKEN[:low]
  s.risk = Itil::ChangeConstants::RISK_KEYS_BY_TOKEN[:low]
  s.change_type = Itil::ChangeConstants::TYPE_KEYS_BY_TOKEN[:minor]
  s.planned_start_date = 2.weeks.from_now - 1.second
  s.planned_end_date = 2.weeks.from_now
  s.project = project
  s.project_id = project[:id]
end

Itil::ChangeBody.seed(:account_id, :change_id) do |s|
   s.change_id = change.id
   s.account_id = account.id
   s.description_html = ""
end

rescue Exception => e
Rails.logger.info "---Inside create_associations\nAccount Id: #{account.id}\n Exception: #{e.message}\n #{e.backtrace.join("\n")}"
end
end

def self.create_activity account, user, project, notable_type, data, desc = 'task.initial'
activity = account.activities.build(:notable_type => notable_type, :description => "activities.projects.#{desc}.long", 
:short_descr => "activities.projects.#{desc}.short", :user => user, :activity_data => data)
activity.notable_id = project[:id]
activity.save
end

ActiveRecord::Base.transaction do

	ActiveRecord::Base.connection.insert("insert into projects(title, description, description_html, status, priority, user_id, account_id, start_date, end_date, created_at, updated_at) VALUES ('#{project_data[:title]}', '#{project_data[:description]}', '#{project_data[:description_html]}', #{ProjectConstants::STATUS_BY_TOKEN[:progress]}, #{ProjectConstants::PRIORITY_BY_TOKEN[:high]}, #{user.id}, #{account.id}, '#{start_date}', '#{end_date}', '#{current_time}', '#{current_time}')")
	project = ActiveRecord::Base.connection.exec_query("SELECT * FROM projects WHERE title = '#{project_data[:title]}' and account_id= #{account.id} and deleted = false").first
	project.symbolize_keys!
	create_activity(account, user, project, "Project", {"title" => "#{project[:title]} (#PRJ-#{project[:display_id]})", "path" => "/projects/#{project[:display_id]}", "name" => project[:title]}, "new_project")

	create_tasks(account, user, project)
	create_associations(account,user, project)

	params =  { :project => { :id => project[:id], :title => project[:title], :description => project[:description], 
								:deleted => false, :account_id => project[:account_id], :owner_id => nil, :user_id => project[:user_id], 
								:human_display_id => "PRJ-#{project[:display_id]}",:display_id => project[:display_id], :status => project[:status], :priority => project[:priority], :created_at => project[:created_at].as_json, 
							:updated_at => project[:updated_at].as_json
							}
			}

	Search::V2::Utils.enqueue_by_id(project[:id],project[:account_id], 'Project', params[:project])

end



