module Project::TasksHelper
	include Itil::ItTasksHelper

	TASKS_SELECTORS = {
			:all => 'itil.task.list_views.all',
			:overdue => 'itil.task.list_views.overdue',
			:open => 'itil.task.list_views.open',
			:inprogress => 'itil.task.list_views.inprogress',
			:unassigned => 'itil.task.list_views.unassigned',
			:completed => 'itil.task.list_views.completed'
	}

	def task_filter_names
		Hash[TASKS_SELECTORS.map { |i| [i[0], I18n.t(i[1])] }]
	end

	def tasks_filter_list
		filter = TASKS_SELECTORS.include?(params[:filter_name].to_s.to_sym) ? params[:filter_name] : 'all'
		list = TASKS_SELECTORS.map do |k, v|
			link_to(I18n.t(v), '', {:id => k.to_s, :class => "filter_item #{ 'selected' if k.to_s == filter }", :onclick => 'return false;'})
		end
	end

	def current_tasks_filter_text
		I18n.t(TASKS_SELECTORS[params[:filter_name].to_s.to_sym] || TASKS_SELECTORS[:all])
	end

	def get_tmp_initial_activity
		task = @parsed_response["notable"] 
	   	type = task["root_id"] ? "Sub task" : "Task" 
	   	user = current_account.all_users.find_by(id: task["user_id"])
	    { 'user_path' => link_to(h(user), user).html_safe, 
	      'type' => type,
	      'created_at' => DateTime.parse(task["created_at"])
	 	}
	end

	# Privilege Helpers
	def manage_all?
		current_user.privilege?(:manage_all_projects)
	end

	def manage_own?
		current_user.privilege?(:manage_own_projects)
	end

	def project_admin?(project)
		manage_all? || project_owner?(project)
	end

	def create_project?
		manage_all? || manage_own?
	end

	#C1
	def task_admin?(project)
		project_admin?(project) || project_member?(project)
	end

	#C2
	def delete_task?(project, task)
		project_admin?(project) || (project_member?(project) && (task_owner?(task) || task_user?(task)))
	end

	#C3
	def owns_project?(project)
		manage_all? || project_owner?(project)
	end

	#C4
	def remove_comment?(project, comment)
		manage_all? || project_owner?(project) || comment_user?(comment)
	end

	#C5
	def view_project?
		current_user.privilege?(:view_projects)
	end

	#C6
	def delete_project?(project)
		delete_all? || (delete_own? && project_owner?(project))
	end

	def can_add_member(project)
		manage_all? || project_member?(project)
	end

	private 

	def project_owner?(project)
		manage_own? && project && current_user.id == project['owner_id']
	end

	def project_member?(project)
		view_project? && project && project['member_ids'].include?(current_user.id)
	end

	def task_owner?(task)
		task && current_user.id == task['owner_id']
	end

	def task_user?(task)
		task && current_user.id == task['user_id']
	end

	def comment_user?(comment)
		view_project? && comment && current_user.id == comment['user_id']
	end

	def delete_own?
		current_user.privilege?(:delete_own_projects)
	end

	def delete_all?
		current_user.privilege?(:delete_all_projects)
	end

end