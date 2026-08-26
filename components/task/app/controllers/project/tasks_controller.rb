class Project::TasksController < ApplicationController

	include ServiceHelpers::ServiceHandler
	include ProjectMethods
	include ProjectsHelper
	include Project::CommonControllerMethods
	include ProjectConstants

	before_action { |c| c.requires_feature :project }
	before_action :watcher_invalid?, only: [:add_watcher]
	before_action :should_validate_user?, except: [:show, :view_tab, :add_watcher]
	before_action :owner_invalid?, only: [:update]
	before_action :forward_to_service, only: [:view_tab, :show, :attach_file, :update, :fetch_time_sheets, :bulk_update_tasks]

	def create
		# need to be refactored
		if user_invalid?(params[:it_task][:owner_id])
			@errors = [ I18n.t("project.owner_no_priv") ]
			if params[:it_task][:parent_id].blank?
				render(:partial => "projects/task_tree_item_loader", :object => nil, :as => 'task') and return
			else
				render(:partial => "/itil/it_tasks/task_tabs/new_subtask", :locals => {:trigger => params[:trigger]}) and return
			end
		end
		forward_to_service
		response = @parsed_response
		if response['status']
			task = response['item']
			parent_id = task['parent_id']
			task = { task => {} }
			load_users(response["item"]['owner_id'])
			render(:partial => "projects/task_tree_item_loader", :object => task_tree(task).to_json, :as => 'task') and return if parent_id.blank?
			render(:partial => "/itil/it_tasks/task_tabs/new_subtask", :locals => {:task => task_tree(task, true).to_json, 
				:parent => task_tree(task).to_json, :parent_id => parent_id.to_s, :trigger => params[:trigger]})
		else
			@errors = response['errors']
			render(:partial => "projects/task_tree_item_loader", :object => nil, :as => 'task') and return if params[:it_task][:parent_id].blank?
			render(:partial => "/itil/it_tasks/task_tabs/new_subtask", :locals => { :task => nil, :parent => nil, :parent_id => params[:it_task][:parent_id], :trigger => params[:trigger]})
		end
	end

	def view_tab
		# params[:tab_type] isn't used directly to avoid brakeman dynamic render path warning
		tab_type = ["comments", "dependencies", "subtasks", "activity"].include?(params[:tab_type]) ? params[:tab_type] : :subtasks
		@results = case tab_type.to_s.to_sym
								 when :comments
									 commenters = @parsed_response["comments"].map { |t| t["user_id"] }
									 load_users(commenters,true)
									 @parsed_response
								 when :dependencies
								 	 load_icons @parsed_response["task_owner_ids"]
									 @parsed_response
								 when :subtasks
								 	 load_icons
									 load_subtasks
								 when :activity
									 load_activities
							 end
		render :partial => "itil/it_tasks/task_tabs/comments", :collection => @results['comments'], :as => "comment", :locals => {project: @results['project'], count: @results['count']} and return if params[:before_id] && tab_type == "comments"
		render :partial => "itil/it_tasks/task_tabs/#{tab_type}".concat('_layout'), :object => @results, :as => "results"
	end

	def show
		@project = @parsed_response['project'] #use project with local scope and pass it in locals as taskable
		task = @parsed_response['task']
		load_users(@project["member_ids"] + task['watcher_ids'])
		render partial: "itil/it_tasks/#{params['my_task'] ? 'edit_mytask_form' : 'task_content'}", locals: {task_json: task, taskable: nil, gc_enabled_for_task: nil, has_gc: false}
	end

	def update
		task = @parsed_response['item']
		if task
			task[:range] = get_available_task_range(task['start_date'], task['due_date'])
			@parsed_response['item'] = task
		end
		render :json => @parsed_response
	end	

	%W(remove_file mark_as_completed add_dependency remove_dependency 
		add_watcher unwatch my_task_completed destroy).each do |type|
		define_method("#{type}") do
			render :json => forward_request
		end
	end

	def fetch_time_sheets
		response = @parsed_response
		time_entries = response["time_sheets"]
		project = response["project"]
		task =  response['item']
		child_tasks = task.delete("child_tasks")
		tasks = [task] + child_tasks 
		child_tasks_time_entries = response["child_tasks_time_sheets"]
		time_entry_user_ids = time_entries.map{|time_entry| time_entry["user_id"]} + child_tasks_time_entries.map{|time_entry| time_entry["user_id"]}
		removed_project_members = time_entry_user_ids - project["member_ids"]
		@removed_members = load_users(removed_project_members, true)
		load_users(project["member_ids"])
		render :partial => "itil/it_tasks/time_entry_content", :locals => {:task => task, :tasks => tasks, :project => project, :time_entries => time_entries, :child_tasks_time_entries => child_tasks_time_entries}
	end

	def attach_file
		task = @parsed_response["object"]
		project = @parsed_response["project"]
		errors = @parsed_response["errors"] 
		response.headers['Content-Type'] = "text/plain" if params['isIE'] # IE Hack !!
		render :json => {:errors => errors} and return unless errors.nil?
		render :json => {:content => render_to_string(:partial => "itil/it_tasks/task_sidepane_attachment", :locals => {:task => task, :project => project})} if task.present? && project.present?
	end

	def bulk_update_tasks
		render :json => @parsed_response
	end

	private

	def owner_invalid?
		render :json => {status: false, errors: [ I18n.t("project.owner_no_priv") ]} and return if user_invalid?(params[:it_task][:owner_id])
		if params.dig(:it_task,:status) && params[:it_task][:status].to_i != STATUS_BY_TOKEN[:completed]
			#setting owner_id as null if owner of the task is a deactivated agent and the task is being reopened
			task = current_account.itil_tasks.by_module(["Project"]).find_by(id: params[:id])
			params[:it_task][:owner_id] = "" if task&.owner&.deactivated_agent?
		end
	end

	def watcher_invalid?
		render :json => {status: false, errors: [ I18n.t("project.watcher_no_priv") ]} and return if user_invalid?(params[:user_id])
	end

	def load_icons arg = nil
		@project = @parsed_response["project"]
		load_users(arg || @project["member_ids"])
	end

	def load_subtasks
		@task = @parsed_response['task']
		sub_tasks = @parsed_response["sub_tasks"]
		if !sub_tasks.blank?
			sub_tasks = parse_keys(sub_tasks)
			task_tree(sub_tasks, true)
		end
	end

	def load_activities
		page = params[:page] || 1
		current_account.activities.includes(:user).where(notable_id: @parsed_response["notable"]["id"], notable_type: "Itil::ItTask").newest_first #.paginate(:page => page, :per_page => 10)
	end

	def generate_analytics_data
		{"account_id" => current_account.id, "project_id" => params["project_id"], "state" => current_account.subscription_from_cache.state}
	end

end