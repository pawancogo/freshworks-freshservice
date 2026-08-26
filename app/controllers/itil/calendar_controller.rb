class Itil::CalendarController < ApplicationController
  include RequesterPmHelper
  include Change::ChangeEventHelper
  include ReadsToSlave

	before_action :feature_check_for_calendar, only: [:index, :generate_pdf]
	before_action :validate_filter_params, only: :generate_pdf
	before_action :check_ember_redirect, only: :index

	def index
		# with new gen PM requesters can see calender; for requesters do not show any tasks
		# freshrelease tasks are fetched from UI with ajax
		@final_data = current_user.agent? ? fetch_calendar_data : []
		respond_to do |format|
			format.html {}
			format.json { render :json => @final_data }
		end
	end

	def generate_pdf
		view_type, events_data = fetch_events_data
		@calendar_view_type = view_type
		@events_data = events_data
		render pdf: 'Change Calendar',
		layout: 'change_calendar_pdf',
		show_as_html: params[:debug].present?, # renders html version if you set debug=true in URL
		template: 'itil/calendar/change_calendar_pdf_view',
		formats: [:html], handlers: :erb,
		footer: { right: '[page] of [topage]' }
  	end

	private

	def fetch_events_data
		time_blocks, view_type = fetch_start_and_end_date
    events, event_data = change_window_filter, []  # fetch the calendar events
    date_options = { format: :short_account_date, include_year: true}
    time_blocks.each do |time_block|
       event_data << {
       	eventRangeTitle: "From #{formated_date(time_block.first, date_options)} to #{formated_date(time_block.last, date_options)}",
        startDate: time_block.first,
        events: events
       }
    end
    return [view_type, event_data]
	end

 # fetch time blocks which maps to pages of pdf
	def fetch_start_and_end_date
    start_date = Time.zone.parse(cname_params[:start_date]).to_datetime
    end_date = fetch_end_date(start_date).to_datetime
    date_diff, view_type = (end_date - start_date).to_i, "agendaDay"
    return [[[start_date, end_date]], view_type] if end_date.to_date.eql? start_date.to_date
    view_type, group_by_type = begin
      if date_diff <= 7
        ["agendaWeek", :cweek]
      else
        ["month", :month]
      end
    end
    time_blocks = (start_date..end_date).group_by(&group_by_type).values.map do |time_block|
       [time_block.first, time_block.last]
    end
    [time_blocks, view_type]
  end

  # Restrict end date to be lesser than 6 months
  def fetch_end_date(start_date)
     max_end_date = start_date + 6.months
     end_date = Time.zone.parse(cname_params[:end_date]).end_of_day
     end_date = (end_date > max_end_date) ? max_end_date : end_date
     cname_params[:end_date] = end_date.to_s
     end_date
  end

  def feature_check_for_calendar
	if params[:type] == 'oncall'
	  unless current_account.features_included?(:oncall_scheduling)
		flash[:error] = t(:'flash.general.access_denied')
		return redirect_to safe_send(Helpdesk::ACCESS_DENIED_ROUTE)
	  end
	  return
	end

    return if current_account.features_included?(:itil_modules)
    render_request_error(:require_feature, 403, feature: :itil_modules)
  end

	def fetch_calendar_data
		agent_id = current_user.id.to_s if params[:start_date].nil?
		agent_id = params[:agent_id] if params[:agent_id]
		group_id = params[:group_id].to_i if params[:group_id]

		start_date	= params[:start_date] ? Time.zone.parse(params[:start_date]).to_fs(:db) : Time.zone.now.beginning_of_week(start_day = :sunday).to_fs(:db)
		end_date = params[:end_date] ? Time.zone.parse(params[:end_date]).to_fs(:db) : Time.zone.now.end_of_week(start_day = :sunday).to_fs(:db)		

		params[:module] ||= :itil_tasks 
		mod_name = (params[:module].in?(%w(itil_tasks itil_changes)) ? params[:module] : "itil_tasks").to_sym

		safe_send("construct_#{mod_name}", start_date, end_date, agent_id, group_id)
	end

	def construct_itil_changes(start_date, end_date, agent_id, group_id)
		return [] unless current_account.features_included?(:itil_modules) && current_user.privilege?(:view_changes)
		modules_to_be_included = [{:responder => :avatar}]
		modules_to_be_included.prepend(:group) if all_groups?(group_id)
		calendar_changes = current_account.itil_changes.active.visible.overdue_inside(start_date,end_date).by_agent(agent_id).
								by_group(group_id).includes(modules_to_be_included)
		delimiter = current_account.ticket_id_delimiter

		calendar_changes.each_with_object([]) { |obj, arr|
			obj_hash = { :title => "#{delimiter}#{obj.human_display_id.sub!("-"," ")}",
						 :profile_pic => obj.responder&.avatar_url_with_expiry(:thumb),
						 :agent_name => obj.owner_name,
						 :start => obj.planned_start_date,
						 :end => obj.planned_end_date,
						 :subject => obj.subject,
						 :priorityCls => obj.priority,
						 :status => obj.status_name }
			obj_hash[:group_name] = obj.group_name if all_groups?(group_id)
			arr << obj_hash
		}
	end

	def construct_itil_tasks(start_date, end_date, agent_id, group_id)
		@time_scoped_tasks = current_account.itil_tasks.non_completed_tasks.overdue_inside(start_date, end_date)

		pvl_arr,no_pvl_arr = get_module_permissions(group_id)

		grp_ids = current_user.agent_groups.pluck(:group_id)
		conditions = build_task_conditions(no_pvl_arr, pvl_arr, grp_ids)
		modules_to_be_included = [{owner: :avatar}]
		modules_to_be_included.prepend(:group) if all_groups?(group_id)#to achieve 'ALL' group functionality

		calendar_tasks = @time_scoped_tasks.by_agent(agent_id).by_group(group_id).where(conditions).includes(modules_to_be_included)

		delimiter = current_account.ticket_id_delimiter
		calendar_data = []
		calendar_tasks.find_each(batch_size: 500) do |obj|
					task_mod = obj.taskable_type.eql?("Project") ? "projects" : obj.taskable_type.split("::")[1].downcase.pluralize
					obj_hash = { :title => "#{delimiter}#{obj.human_display_id} - #{obj.title}",
								 :agent_name => obj.owner.try(:name),
				 				 :profile_pic => obj.owner&.avatar_url_with_expiry(:thumb),
				 				 :start => obj.due_date,
								 :end => obj.due_date + 30.minutes,#provided for UI purpose to range a task item(30 minutes) 
								 :task_id => obj.id,
								 :status => obj.translated_status_name,
								 :task_display_id => obj.display_id,
								 :module_display_id => obj.taskable_display_id,
				 				 :module_name => task_mod,
								 :edit_permission => is_task_editable(task_mod.to_sym, obj, grp_ids)
								}
					obj_hash[:group_name] = obj.group.try(:name) if all_groups?(group_id)
					calendar_data << obj_hash
				end
		if current_account.features_included?(:delegate_approvals)
			calendar_delegates = current_account.delegations.overdue_inside(start_date, end_date).where(["user_id = ? or delegatee_id = ?", agent_id, agent_id]).includes({user: :avatar}, :delegatee)
			calendar_delegates.each_with_object(calendar_data) { |obj|
				from = (current_user.id == obj.user_id) ? "#{t('itil.calendar.you')} #{t('itil.calendar.have')}" : "#{obj.user.name} #{t('itil.calendar.has')}"
				to = is_current_user_delegatee?(obj) ? "#{t('itil.calendar.you')}" : obj.delegatee.name
				obj_hash = { :title => t('itil.calendar.delegate_title', :from_name => from, :to_name => to),
							 :profile_pic =>(is_current_user_delegatee?(obj) && obj.user&.avatar_url_with_expiry(:thumb)),
							 :start => obj.start_date,
							 :end => obj.end_date,
							 :module_name => 'delegates',
							 :subject => obj.notes,
							 :hover_required => is_current_user_delegatee?(obj) }
				calendar_data << obj_hash
			}
		end
		calendar_data
	end

	#labels modules as privileged and unprivileged
	def get_module_permissions group_id
		pvl_arr,no_pvl_arr = [],[]
		
		if current_user.can_view_all_tickets?
			pvl_arr << :"Helpdesk::Ticket" 
		else
			no_pvl_arr << :"Helpdesk::Ticket"
		end
		get_permissible_parent_ids(:ticket, :"Helpdesk::Ticket")
		# don't show FS project mgmt. tasks if new gen PM exists
		(current_user.privilege?(:view_projects) ? pvl_arr << :Project : no_pvl_arr << :Project) unless group_id.present? || current_account.features_included?(:fr_project)
		return [pvl_arr, no_pvl_arr] unless current_account.features_included?(:itil_modules)

		CommonConstants::ITIL_MODULES.each do |key|
			mod_class = :"Itil::#{key.to_s.camelize}"
			no_pvl_arr << mod_class and next unless current_user.privilege?(:"view_#{key}s")
			pvl_arr << mod_class and next if current_user.agent.send(:"all_#{key}s_permission")
			
			no_pvl_arr << mod_class
			get_permissible_parent_ids(key, mod_class)
		end
		[pvl_arr, no_pvl_arr]
	end

	def get_permissible_parent_ids mod, mod_class
		mod_assoc = mod.eql?(:change) ? :itil_changes : mod.to_s.pluralize
		task_mod_ids = @time_scoped_tasks.where(taskable_type: mod_class).select(:taskable_id).pluck(:taskable_id).uniq
		instance_variable_set(:"@#{mod}_ids", current_account.send(mod_assoc).permissible(current_user).select(:id).where(id: task_mod_ids).pluck(:id) ) if task_mod_ids.present?
	end

	#1st condition is to access privileged modules entirely
	#2nd condition - basic task privilege for unprivileged modules - agent_assigned_tasks and group_assigned_tasks
	#3rd condition - fetches permissble items whose tasks will be accessible
	def build_task_conditions(no_pvl_arr, pvl_arr, grp_ids)
			ticket_scopes = current_user.privileged_workspaces_groups_by_scope(:ticket, :manage_tickets)
			problem_scopes = current_user.privileged_workspaces_groups_by_scope(:problem, :view_problems)
			change_scopes = current_user.privileged_workspaces_groups_by_scope(:change, :view_changes)
			release_scopes = current_user.privileged_workspaces_groups_by_scope(:release, :view_releases)
			all_task_workspaces = []
			all_ticket_task_workspaces = []
      all_ticket_task_workspaces += ticket_scopes[:all][:ws] if ticket_scopes.dig(:all, :ws)
      all_task_workspaces += problem_scopes[:all][:ws] if problem_scopes.dig(:all, :ws)
      all_task_workspaces += change_scopes[:all][:ws] if change_scopes.dig(:all, :ws)
      all_task_workspaces += release_scopes[:all][:ws] if release_scopes.dig(:all, :ws)
			if account.secret_groups_enabled? && ticket_scopes.dig(:all)
				unaccessible_group_ids = current_user.unaccessible_group_ids_to_user
	      unaccessible_group_ids.insert(0, 0) if unaccessible_group_ids.blank?
	      conditions = ["((taskable_type = \"Helpdesk::Ticket\" && group_id not in (?)) && workspace_id in (?) )", unaccessible_group_ids, all_ticket_task_workspaces]
			else
				conditions = ["workspace_id in (?)", all_ticket_task_workspaces + all_task_workspaces]
			end
			conditions[0] << " || (owner_id = ?) || (group_id in (?))"
			conditions.concat([current_user.id, grp_ids])
			conditions[0] << " || (taskable_type = \"Helpdesk::Ticket\" && taskable_id in (#{@ticket_ids.join(',')}) )" if @ticket_ids.present?
			return conditions unless current_account.features_included?(:itil_modules)
			CommonConstants::ITIL_MODULES.each do |key|
				next if instance_variable_get("@#{key}_ids").blank?
				mod_class = "Itil::#{key.to_s.camelize}"
				conditions[0] << " || (taskable_type = \"#{mod_class}\" && taskable_id in (#{instance_variable_get("@#{key}_ids").join(',')}) )"
			end
			conditions
	end

	def is_task_editable mod, obj, grp_ids
		@task_privileges ||=  { :tickets => true,
							:problems => current_user.privilege?(:edit_problems),
							:changes => current_user.privilege?(:edit_changes),
							:releases => current_user.privilege?(:edit_releases),
							:projects => (current_user.privilege?(:manage_own_projects) || current_user.privilege?(:manage_all_projects))
		}
		@task_privileges[mod] || (obj.owner_id == current_user.id) || obj.group_id.in?(grp_ids)
	end

	def is_current_user_delegatee?(obj)
		current_user.id == obj.delegatee_id
	end

	def all_groups?(group_id)
		group_id == CommonConstants::CALENDAR_ALL_GROUPS
	end

	# def construct_tickets(start_date, end_date, agent_id, group_id)
	# 	calendar_tickets = current_account.tickets.permissible(current_user).unresolved.visible.overdue_inside(start_date,end_date).by_agent(agent_id).
	# 								by_group(group_id).includes(responder: :avatar)
	# 	ticket_delimiter = current_account.ticket_id_delimiter

	# 	calendar_tickets.each_with_object([]) { |obj, arr|
	# 		obj_hash = { :title => "#{ticket_delimiter}#{obj.human_display_id.sub!("-"," ")}",
	# 					 :profile_pic =>(obj.responder && obj.responder.avatar) ? obj.responder.avatar.expiring_url : nil,
	# 					 :start => obj.due_by,
	# 					 :subject => obj.subject,
	# 					 :priorityCls => obj.priority_name }
	# 		arr << obj_hash
	# 	}
	# end

	def check_ember_redirect
		redirect_to '/a/calendar' unless params[:type] == 'oncall'
		flash[:notice] = t(:'flash.general.access_denied') and return redirect_to safe_send(Helpdesk::ACCESS_DENIED_ROUTE) if current_user.business_agent?
	end

	def controller_specific_fields
		%w(advanced_data_hash).freeze
	end
end