# frozen_string_literal: true
class ProjectsController < ApplicationController

	include ServiceHelpers::ServiceHandler
	include ProjectConstants
	include ProjectMethods
	include Project::CommonControllerMethods
	include ProjectsHelper
	include LinkProjectControllerMethods
	include ActionView::Helpers::TextHelper
	include Itil::Permissions
	include Itil::PermissibleMethods
	include ApplicationHelper

	before_action { |c| c.requires_feature :project }

	before_action :should_validate_user?, only: [:update, :attach_ci, :attach_file, :remove_file, :remove_member, :add_members]
	before_action :validate_for_destroy?, only: [:destroy, :restore, :delete_forever]
	before_action :whitelist_requests, only: [:attach_ci]
	# before_action :forward_request, :only => [:index, :show, :create, :attach_request, :detach_request, :task_filters, :view_tab, :remove_member, :list_projects, :get_project]
	before_action :forward_request, except: [:attach_ci, :remove_file, :update, :new_project, :add_members, :load_detach, :list_incidents, :list_changes, :link_incident, :unlink_incident, :link_change, :unlink_change, :timeline_feedback, :get_project]

	before_action :set_selected_tab

	before_action :load_project, only: [:link_incident, :unlink_incident, :link_change, :unlink_change, :load_detach, :attach_ci]
	before_action :verify_assoc_permission, only: [:link_incident, :link_change]
	before_action :verify_dissoc_permission, only: [:unlink_incident, :unlink_change]
	before_action :verify_project_permission, only: [:attach_ci, :link_incident, :link_change, :unlink_incident, :unlink_change]

  	TAB_TYPE = %w[tasks associations activity]

	def index
		load_projects
		if request.xhr? and !pjax_request?
			render(:partial => "project_tile", :collection => @projects, :as => :project)
		end
	end

	def timeline_feedback
		if params["feedback"]
      		CustomMailer.post({from: current_user.email, 
                to: Freshservice::Support.email,
                subject: t('project.feedback.subject', :full_domain => current_account.full_domain),
                content: t('project.feedback.content',
                :account_name => current_account.name,
                :full_domain => current_account.full_domain,
                :feedback => params["feedback"],
                :user_name => current_user.name,
                :user_email => current_user.email)}).deliver_custom 
            render :json => {'status_code' => '200'}.to_json
    	end 
	end

	def clone_project
		render :json => soa_response
	end

	def attach_file
		project = soa_response["object"]
		errors = soa_response["errors"] 
		response.headers['Content-Type'] = "text/plain" if params['isIE'] # IE Hack !!
		render :json => {:errors => errors} and return unless errors.nil?
		render :json => {:content => render_to_string(:partial => "project_attachments_section", :locals => {:project => project})} if project.present?
	end

	def remove_file
		render :json => forward_request
	end

	def create #need to check status?
		if soa_response["errors"].blank?
			format_response
			@project.symbolize_keys!
			process_item
			soa_response[:redirect_to] = params[:redirect_to] if params[:redirect_to]
			soa_response[:associater] = {:module_type => params['module_type'], :subject => @module && @module.subject}
		end
		render :json => soa_response
	end

	def show
		format_response
	end

	def update
		from_sidebar = (params['trigger'].to_s == "sidebar")
		if from_sidebar && params[:project][:owner_id].present? #TODO check only owner_id soa doesn't need from_sidebar checks
			owner = current_account.users.includes(:avatar).find_by(id: params[:project][:owner_id]) #TODO check collaborator else use agents from cache detect
			@users = [owner].compact
			render :json => {errors: I18n.t("project.owner_no_priv")} and return if has_no_priv(owner)
		end
		forward_request
		if from_sidebar
			set_project_errors
			render :partial => 'summary'
		else
			render :json => soa_response
		end
	end

	def destroy # soft delete
		response = soa_response
		if response["status"]
			project = {"title" => response["title"], "id" => response["id"], "display_id" => response["display_id"]}
			unlink_requests(project)
			flash[:no_fade_notice] = t('project.archive_success', :title => truncate(response["title"], :length => 75), :link => project_path(response["display_id"])).html_safe
			soa_response['redirect_to'] = projects_path
			render :json => soa_response #why cant we use redirect to
		else
			flash[:notice] = t('project.archive_failed')
			render :json => soa_response
		end
	end

	def restore
		response = soa_response
		if response["status"]
			flash[:no_fade_notice] = t('project.restore_success', :title => truncate(response["title"], :length => 75), :link => project_path(response["display_id"])).html_safe
		else
			flash[:notice] = t('project.restore_failed')
		end
		redirect_to project_path(response["display_id"])
	end

	def delete_forever
		response = soa_response
		if response["status"]
			flash[:notice] = t('project.delete_forever_success', :title => truncate(response["title"], :length => 75)).html_safe
			redirect_to projects_path
		else
			flash[:notice] = t('project.delete_forever_failed')
			redirect_to project_path(response["display_id"])
		end
	end

	def new_project
		#ticket is rendered by default
		parent_module = ("change".eql?(params[:type]) ? "itil_changes" : "tickets")
		@linked_item = current_account.send(parent_module).find_by(display_id: params[:id])
		subject = @linked_item.subject
		description_html = "<br /> #{@linked_item.description_html}"
		render :partial => "new_linked_project", :locals => {:redirect_to => params[:redirect_to], :type => params[:type], :subject => subject, :description_html => description_html}
	end

	def add_members
		invalid_users = whitelist_members
		forward_request

		set_project_errors
		@errors = {:priv_errors => invalid_users} if invalid_users.present?
		render :partial => 'project_members_list_loader'
	end

	def remove_member
		# @requested_ids = params[:project][:member_id] # requested
		set_project_errors
		render :partial => 'project_members_list_loader'
	end

	def view_tab
		@pagination = soa_response['paginate']
		#task is rendered by default
		tab = TAB_TYPE.include?(params[:tab_type]) ? params[:tab_type] : "tasks"
		results = case tab
								when "associations"
									load_associations
								when "activity"
									activities = load_activities
									@pagination = {'total_pages' => activities.total_pages}
									activities
								else
									@project = soa_response["project"]
									load_users(@project["member_ids"])
									load_tasks
							end

		render(partial: 'itil/it_tasks/task_tabs/activity', collection: results, as: :activity) and return if can_paginate && 'activity'.eql?(tab)
		render(:partial => "projects/tabs/view_#{tab}", :object => results, :as => :results)
	end

	def task_filters
		tasks = soa_response["tasks"]
		@project = soa_response["project"]
		@pagination = soa_response["paginate"]
		load_users(@project["member_ids"])
		tasks = parse_keys(tasks)
		tasks = task_tree(tasks)
		
		#render(:partial => "projects/task_content_item", :collection => tasks, :as => :task) and return if can_paginate
		render(:partial => "projects/tasks_content", :locals => {:tasks => tasks, :current_filter => params[:filter_name], :pagination => @pagination})
	end

	def item_url
		project_path :anchor => "associations"
	end

	def export_time_entries
		params[:portal_url] = main_portal? ? current_account.host : current_portal.portal_url
		params[:project] = soa_response["project"]
		params[:time_entry_ids] = soa_response["time_entry_ids"]
		SidekiqWorker.enqueue(Export::ProjectTimeSheetsExport, params)
		redirect_to project_path
	end

	def load_project_timeline
		projects = soa_response["object"]
		respond_to do |format|
			format.json {render :json => {:projects => projects}}
		end
	end

	def get_project_card_info
		project = soa_response["object"]
		load_users project["owner_id"]
		project.merge!(avatar_info project["owner_id"])
		respond_to do |format|
			format.json {render :json => {:project => project}}
		end
	end

	def get_timeline_tasks
		data = soa_response["data"]
		owner_ids = data.map{|x| x["task_owner"]}
		owners = current_account.all_agents_from_cache.each_with_object({}) do |agent, hh|
			hh[agent.user_id] = agent.user.name if owner_ids.include?(agent.user_id)
		end
		data.each do |task|
			owner_name = task["task_owner"] ? owners[task["task_owner"]] : nil
			task.merge!({"owner_name" => owner_name})
		end
	  	render :json => soa_response
	end

	def get_project
		params[:read_only] = !current_user.privilege?(:view_projects)
		forward_request
		render :json => soa_response
	end

	private

	def avatar_info owner_id
		{"owner_name" => @users[owner_id] && @users[owner_id].name, "user_avatar" => user_avatar(@users[owner_id], :thumb, "preview_pic", {:width => "100px", :height => "100px"})}
	end

	def verify_project_permission
		handle_responses(project_path(:id => @project["display_id"], :anchor => "associations"),nil, I18n.t("project.owner_no_priv")) if no_edit_priv
	end

	def can_paginate
		params[:paginate] == 'true'
	end

	def unlink_requests project
		project.symbolize_keys!
		[:itil_tickets, :itil_changes].each do |elem|
			current_account.send(elem).where(project_id: project[:id]).each do |itil_obj|
				itil_obj.project = project
				itil_obj.update_attribute(:project_id, nil)
			end
		end

		Cmdb::Request.where(account_id: current_account.id, requestable_type: "Project", requestable_id: project[:id]).destroy_all
	end

	def process_item #check the hidden identifiers from the form
		update_itil_ticket if params[:ticket_display_id]
		update_itil_change if params[:change_display_id]
	end

	def update_itil_ticket
		@module = current_account.tickets.find_by(display_id: params[:ticket_display_id])
		ticket = @module.itil_ticket
		ticket.project = @project
		ticket.link_project @project[:id]
	end

	def update_itil_change
		@module = current_account.itil_changes.find_by(display_id: params[:change_display_id])
		@module.project = @project
		@module.link_project @project[:id]
	end

	def set_project_errors
		@project = soa_response["object"]
		@errors = soa_response["errors"]
		load_users(@project["member_ids"]) if @project
	end

	def format_response
		@project = soa_response["object"]
		owner_id = @project["owner_id"]
		load_users(@project["member_ids"])
		@project["owner_name"] = owner_id ? @users[owner_id].try(:name) : nil
	end

	def whitelist_members
		return nil if params[:project][:members_attributes].nil?
		members_from_param = load_selected_users
		valid_users, invalid_users = [], []
		users = members_from_param.blank? ? [] : load_new_members(members_from_param)
		users.each do |elem|
			(elem.abilities.exclude?(:view_projects) ? invalid_users : valid_users).push(elem.id)
		end
		(params[:project][:members_attributes] ||= {})[:user_ids] = valid_users.join(",")
		invalid_users
	end

	def filter_invalid obj
		current_account.send(obj).visible.where(id: request_ids).map(&:id)
	end

	def load_new_members arg
		current_account.users.where(id: arg)
	end

	def load_selected_users
		has_owner_param ? member_ids.push(owner_id) : member_ids
	end

	def has_owner_param
		!params[:project][:owner_id].blank?
	end

	def owner_id
		params[:project][:owner_id].to_i
	end

	def member_ids
		((params[:project][:members_attributes] || {})[:user_ids] || "").split(",").map(&:to_i)
	end

	def request_ids
		((params[:project][:requests_attributes] || {})[:request_ids] || "").split(",").map(&:to_i)
	end

	def has_no_priv owner
		!owner || (owner.abilities & [:manage_all_projects, :manage_own_projects]).blank?
	end

	def cname
		@cname ||= controller_name.singularize
	end

	def load_projects
		@projects = soa_response["object"]
		@pagination = soa_response["paginate"]
		owner_ids = (@projects.map { |arr| arr["owner_id"] })
		load_users owner_ids
		@projects.each do |project|
			owner_id = project["owner_id"]
			project["owner_name"] = @users[owner_id].name if owner_id && @users[owner_id]
		end
	end

	def load_tasks
		tasks = soa_response["tasks"]
		@filter = params[:filter_name] || 'all'
		if !tasks.blank?
			tasks = parse_keys(tasks)
			task_tree(tasks)
		end
	end

	def load_associations associations = {}
		@project = soa_response["object"]
		project_id = @project["id"]
		associations[:tickets] = current_account.tickets.visible.joins("INNER JOIN itil_tickets ON helpdesk_tickets.id = itil_tickets.ticket_id and 
			helpdesk_tickets.account_id = itil_tickets.account_id").where("itil_tickets.project_id = ?", project_id).select("display_id, subject, ticket_type")
		associations[:changes] = current_account.itil_changes.visible.where("project_id = ?", project_id).select("display_id,subject")
		associations[:items] = current_account.config_items.of_project(project_id).select("cmdb_requests.id as request_id,cmdb_config_items.id, display_id,name")
		associations
	end

	def load_activities
		@project = soa_response["notable"]
		page = params[:page] || 1
		current_account.activities.includes(:user).where(notable_id: soa_response["notable"]["id"], notable_type: "Project").newest_first.paginate(:page => page, :per_page => 10)
	end

	def set_selected_tab
		@selected_tab = :projects
	end

end
