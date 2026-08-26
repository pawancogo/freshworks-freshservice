# frozen_string_literal: true

class ActivitiesLog::Transformers::ActivityTransformer
	include Enrichment::Constant
	include Rails.application.routes.url_helpers
	include DateTimeFormatter
	include ParserUtil
	include MspContentChange
	include Itil::RouteHelper
	include Itam::AuthGateway::Device42Core::Constants

	def extract_start_token(url)
		Rack::Utils.parse_nested_query(url)["start_token"] || ""
	end

	def append_start_token_to_parsed_activities(parsed_activities, start_token)
		next_cursor = { before_time: @params_obj[:before], start_token: start_token }
		if parsed_activities.present?
			parsed_activities.last.merge!(next_cursor)
		elsif start_token.present?
			parsed_activities << next_cursor
		end
	end

	def initialize(response = nil, args = {})
		@response = response
		@params_obj = args
	end

	def generate_link(args)
		case args[:type]&.to_sym
			when :alert
			 	"<a target='_blank' href='/a/alerts/#{args[:id]}'>#{args[:name]}(#Alert-#{args[:id]})</a>"
			when :alert_rule
			 	"<a target='_blank' href='/a/admin/itom/alert-rules/#{args[:id]}'>#{args[:name]}</a>"
      when :schedule
        "<a target='_blank' href='/ws/#{args[:workspace_id]}/a/admin/itom/oncall-schedules/#{args[:id]}'>#{args[:name]} / #{args[:shift]}</a>"
      when :email_communications
        "<a data-activity-transition-type='#{args[:type]}' data-activity-transition-id='#{args[:id]}'>#{args[:email_subject]}</a>"
		  when :escalation_policy
				"<a target='_blank' href='/ws/#{args[:workspace_id]}/a/admin/itom/oncall-schedules/#{args[:schedule_id]}/escalation-policies/#{args[:id]}'>#{args[:name]}</a>"
		  when :shift
				"<a target='_blank' href='/ws/#{args[:workspace_id]}/a/admin/itom/oncall-schedules/#{args[:schedule_id]}/shift/#{args[:id]}/edit'>#{args[:name]}</a>"
			when :sp_incident
				"<a target='_blank' href='#{args[:url]}'>#{args[:sp_incident_title]}</a>"
      when :post_incident_report
        "<a target='_blank' href='/a/tickets/#{args[:ticket_display_id]}/post-incident-report'>#{args[:subject]}(#PIR-#{args[:display_id]})</a>"
    when :ticket, :incident
				"<a target='_blank' href='#{helpdesk_ticket_path(args[:id])}'>#{args[:name]}(##{Helpdesk::Ticket.find_by(display_id: args[:id]).human_display_id})</a>"
			when :problem
				"<a target='_blank' href='#{itil_problem_path(args[:id])}'>#{args[:name]}(#PRB-#{args[:id]})</a>"
			when :change
				"<a target='_blank' href='#{itil_change_path(args[:id])}'>#{args[:name]}(#CHN-#{args[:id]})</a>"
			when :journey_request
				"<a target='_blank' href='/a/journeys/requests/#{args[:id]}' rel='noreferrer'>#{args[:name]}(#JNY-#{args[:id]})</a>"
		when :purchase_order
				"<a target='_blank' href='#{"/a/purchase_orders/" + args[:id].to_s}'>#{args[:name]}(#{args[:po_number]})</a>"
			when :release
				"<a target='_blank' href='#{itil_release_path(args[:id])}'>#{args[:name]}(#REL-#{args[:id]})</a>"
			when :project
				"<a target='_blank' href='#{project_path(args[:id])}'>#{args[:name]}(#PRJ-#{args[:id]})</a>"
			when :user
        generate_user_link(args)
			when :owner, :requester, :assigned_to_agent
			"<a target='_blank' href='#{user_path(args[:id])}'>#{args[:name]}</a>"
			when :agent
				"<a target='_blank' href='#{agent_path(args[:id])}'>#{args[:name]}</a>"
			when :cab
				"<a target='_blank' href='#{itil_cab_path(args[:id])}'>#{args[:name]}</a>"
			when :requester_groups
				"<a target='_blank' href='#{workspace_url_generator("/itil/requester_groups/#{args[:id]}/edit", workspace_id: args[:workspace_id] || Workspace.mode_based_workspace_id)}'>#{args[:name]}</a>"
			when :department
        generate_department_link(args)
      when :asset
        if Account.current.itam_powered_from_device42?
          "<a target='_blank' href='#{LANDING_PAGE_ENDPOINTS[args[:type]]}/#{args[:id]}'>#{args[:name]}</a>"
        else
          "<a target='_blank' href='#{cmdb_item_path(args[:id])}'>#{args[:name]}</a>"
        end
      when :device, :resource, :business_service
        "<a target='_blank' href='#{LANDING_PAGE_ENDPOINTS[args[:type]]}/#{args[:id]}'>#{args[:name]}</a>"
			when :service
				Account.current.features_included?(:service_awareness) ? "<a target='_blank' href='/a/services/#{args[:id]}'>#{args[:name]}</a>" : "<a target='_blank' href='#{cmdb_item_path(args[:id])}'>#{args[:name]}</a>"
			when :attachment
				"<a target='_blank' href='#{args[:id] ? helpdesk_attachment_path(args[:id]) : args[:url]}'>#{args[:name]}</a>"
			when :application
				"<a target='_blank'  href='/a/applications/#{args[:id]}'>#{args[:name]}</a>"
			when :group
        generate_agent_group_link(args)
			when :product
				"<a target = '_blank' href = '#{itil_product_path(args[:id])}'>#{args[:name]}</a>"
			when :vendor
				"<a target = '_blank' href = '#{itil_vendor_path(args[:id])}'>#{args[:name]}</a>"
			when :location
				"<a target = '_blank' href = '#{edit_cmdb_location_path(args[:id])}'>#{args[:name]}</a>"
			when :change_task
				tasks_path = "#{itil_change_path(args[:id])}#tasks"
				construct_task_human_display_id tasks_path, args[:task_display_id], args[:name]
		when :problem_task
				tasks_path = "#{itil_problem_path(args[:id])}#tasks"
				construct_task_human_display_id tasks_path, args[:task_display_id], args[:name]
			when :task
				tasks_path = construct_modern_ui_url('tickets', args[:id], 'tasks')
				construct_task_human_display_id tasks_path, args[:task_display_id], args[:name]
		when :rule
				case args[:rule_type]
					when Va::Config::BUSINESS_RULE
						"<a target='_blank' href='/itil/ticket_va/#{args[:id]}/edit'>#{args[:name]}</a>"
					when Va::Config::SUPERVISOR_RULE
						options = {id: args[:id], workspace_id: args[:workspace_id]}
						url = "/admin/supervisor_rules/#{args[:id]}/edit"
            "<a target='_blank' href='#{workspace_url_generator(url, **options)}'>#{args[:name]}</a>"
					when Va::Config::OBSERVER_RULE
						"<a target='_blank' href='/itil/ticket_observer/#{args[:id]}/edit'>#{args[:name]}</a>"
					when Va::Config::SCENARIO_AUTOMATION
						"<a target='_blank' href='/helpdesk/scenario_automations/#{args[:id]}/edit'>#{args[:name]}</a>"
					when Va::Config::PROBLEM_OBSERVER_RULE
						"<a target='_blank' href='/itil/problem_observer/#{args[:id]}/edit'>#{args[:name]}</a>"
					when Va::Config::TICKET_WORKFLOW
						automator_url = workspace_url_generator("/admin/ticket_automators/#{args[:id]}", workspace_id: args[:workspace_id])
						"<a target='_blank' href='#{automator_url}'>#{args[:name]}</a>"
					when Va::Config::PROBLEM_WORKFLOW
						automator_url = workspace_url_generator("/admin/problem_automators/#{args[:id]}", workspace_id: args[:workspace_id])
						"<a target='_blank' href='#{automator_url}'>#{args[:name]}</a>"
					when Va::Config::RELEASE_WORKFLOW
						"<a target='_blank' href='/admin/release_automators/#{args[:id]}'>#{args[:name]}</a>"
					when Va::Config::CHANGE_WORKFLOW
						automator_url = workspace_url_generator("/admin/change_automators/#{args[:id]}", workspace_id: args[:workspace_id])
						"<a target='_blank' href='#{automator_url}'>#{args[:name]}</a>"
					when Va::Config::TASK_WORKFLOW
						automator_url = workspace_url_generator("/admin/task_automators/#{args[:id]}", workspace_id: args[:workspace_id])
						"<a target='_blank' href='#{automator_url}'>#{args[:name]}</a>"
					when Va::Config::ASSET_WORKFLOW
						"<a target='_blank' href='/admin/asset_automators/#{args[:id]}'>#{args[:name]}</a>"
					when Va::Config::ALERT_WORKFLOW
						automator_url = workspace_url_generator("/admin/alert_automators/#{args[:id]}", workspace_id: args[:workspace_id])
						"<a target='_blank' href='#{automator_url}'>#{args[:name]}</a>"
					else
						args[:name]
				end
			when :sla_policy
				"<a target='_blank' href='#{resource_locator('sla_policy', :edit, id: args[:id], workspace_id: args[:workspace_id])}'>#{args[:name]}</a>"
			when :change_sla_policy
				"<a target='_blank' href='#{resource_locator('change_sla_policy', :edit, id: args[:id], workspace_id: args[:workspace_id])}'>#{args[:name]}</a>"
			when :associate, :disassociate
				"<a target='_blank' href='#{args[:url]}'>##{args[:id]}</a>"
		when :problem_sla_policy
				"<a target='_blank' href='#{resource_locator('problem_sla_policy', :edit, id: args[:id], workspace_id: args[:workspace_id])}'>#{args[:name]}</a>"
			when :freshrelease
				"<a target='_blank' href='#{args[:url]}'>#{args[:name]}</a>"
			when :business_hour
				"<a target='_blank' href='#{resource_locator('admin_business_calendar', :edit, id: args[:id], workspace_id: args[:workspace_id])}'>#{args[:name]}</a>"
			when :ola_policy
				 "<a target='_blank' href='#{resource_locator('ola_policy', :edit, id: args[:id], workspace_id: args[:workspace_id])}'>#{args[:name]}</a>"
			when :assignment_policy
				 "<a target='_blank' href='#{workspace_url_generator("/a/admin/policies-rules/ticket-assignment-policy/#{args[:id]}/edit", workspace_id: args[:workspace_id])}'>#{args[:name]}</a>"
			when :change_risk_policy
				change_risk_react_link("/admin/change-risk-policies/#{args[:id]}/edit-policy", args[:workspace_id], args[:name])
			when :change_risk_profile
				change_risk_react_link("/admin/change-risk-policies/#{args[:id]}/edit-risk-profile", args[:workspace_id], args[:name])
			else
		end
	end

	def construct_task_human_display_id(tasks_path, task_display_id, name)
		task_human_display_id = " (##{task_display_id})" if task_display_id
		"<a target='_blank' href='#{tasks_path}'>#{name}#{task_human_display_id}</a>"
	end

	def is_valid_date? date_string
		Date.strptime(date_string) rescue false
	end

	def bold_tag(content)
		"<b>#{content}</b>"
	end

	def workspace_url_generator(existing_url, **options)
	  workspace_id = route_workspace_id(options)
	  workspace_id.present? ? "/ws/#{workspace_id}#{existing_url}" : existing_url
	end

	def route_workspace_id(options)
	  return Workspace.primary_workspace_display_id if Workspace.single_workspace_mode
	  user_workspaces = User.current.user_workspaces(:view_admin)
	  options[:workspace_id] || Workspace.current&.display_id || user_workspace(user_workspaces)
	end

	def user_workspace(workspaces)
	  workspace ||= workspaces.detect { |ws| ws.primary.eql?(true) || ws.template_type.eql?(Workspace::TEMPLATE_TYPE[:global]) }&.make_current || workspaces.first&.make_current
	  workspace&.display_id
	end	

	def account_format_date_in_user_time_zone date_time_as_string, options = {}
		return "----" if date_time_as_string.nil?
		options[:format] = :short_day_with_week if (date_only_value = date_from_date_string(date_time_as_string))
		formated_date((date_only_value || Time.zone.parse(date_time_as_string)),options)
	end

	def generate_webhook_v2_activity(activity, system_activity, rule_link = nil)
		rule_link ||= generate_link({type: :rule, rule_type: activity[:actor][:type].to_i,
			                     id: activity[:content][:system_changes][:id],
			                     name: activity[:content][:system_changes][:name],
			                     workspace_id: activity.dig(:content, :system_changes, :workspace_id)
		                           })
		webhook_result = activity.dig(:content, :system_changes, :webhook_v2_properties, :webhook_result)
		attempt_no = activity.dig(:content, :system_changes, :webhook_v2_properties, :attempt_no)
		result_key = "common_activities.system.result_#{webhook_result}"
		if webhook_result.eql?(Webhook::RESULT_FAILURE) && attempt_no != 0
			system_activity[:content] = I18n.t(
					'common_activities.system.workflow_webhook_failure',
					rule_link: rule_link, retry_interval: activity.dig(:content, :system_changes, :webhook_v2_properties, :webhook_retry_interval),
					action_node_name: activity.dig(:content, :system_changes, :webhook_v2_properties, :action_node_label),
					webhook_result: I18n.t(result_key),
					attempt_no: attempt_no
			)
		else
			system_activity[:content] = I18n.t(
					'common_activities.system.workflow_webhook_success',
					rule_link: rule_link, retry_interval: activity.dig(:content, :system_changes, :webhook_v2_properties, :webhook_retry_interval),
					action_node_name: activity.dig(:content, :system_changes, :webhook_v2_properties, :action_node_label),
					webhook_result: I18n.t(result_key)
			)
		end
		system_activity
	end

  def send_email_options(mod, options, obj = {})
    arr = ((mod == :change) ? CHANGE_SEND_EMAIL : TICKET_SEND_EMAIL)
    arr.each do |val|
      options.each do |act|
        if act[val].present? && act[val].is_a?(Hash)
          obj[val] ||= {}
          obj[val].merge!(act[val])
        elsif act[val].present?
          obj[val] ||= []
          (obj[val].push(act[val])).flatten!
        end
      end
    end
    return obj
  end

  # Transforms an activity's actor information into a structured hash.
  #
  # This method takes an `activity` hash and extracts the actor's information from it.
  # If the actor is of type `Enrichment::Constant::USER_TYPE`, it uses the system user
  # as the actor, otherwise, it extracts the actor's ID and name from the activity.
  #
  # @param activity [Hash] The activity hash containing actor information.
  # @return [Hash] A structured hash with `id` and `name` keys representing the actor.
  def transform_actor(activity)
    # Use the system actor if the activity's actor type is not USER_TYPE.
    system_actor = Account.current.system_user_from_cache unless activity.dig(:actor, :type).eql?(Enrichment::Constant::USER_TYPE)

    # Construct the actor hash with id and name.
    {
      id: system_actor ? system_actor.id : activity.dig(:actor, :id).to_i,
      name: activity.dig(:actor, :name)
    }
  end
  # Checks if the given user_id is the system user
  #
  # @param user_id [Integer] The user ID to check
  # @return [Boolean] true if the user_id matches the system user
  def system_user?(user_id)
    user_id == Account.current.system_user_from_cache&.id
  end

  # Generates department link based on account mode (MSP vs ITSM)
  # For MSP: /a/clients/{workspace_id}?current_tab=departments&selected_item={department_id}
  # For ITSM: /itil/departments/{department_id}
  def generate_department_link(args)
    WorkspaceStrategies::Helpers::Activity.fetch(
      'department_link_url',
      department_id: args[:id],
      department_name: args[:name],
      workspace_id: args[:workspace_id],
      itil_department_path: method(:itil_department_path)
    )
  end

  # Generates user link based on user type and account mode
  # For MSP accounts, system user should not be rendered as a link since there's no profile page
  # For regular users, generates a clickable link to the user profile
  def generate_user_link(args)
    if system_user?(args[:id]) && !WorkspaceStrategies::Helpers::Activity.fetch('show_system_user_link?')
      bold_tag(args[:name])
    else
      "<a target='_blank' href='#{WorkspaceStrategies::Helpers::User.fetch('user_profile_link', args[:id], user_path(args[:id]))}'>#{args[:name]}</a>"
    end
  end

  # Generates agent group link based on account mode (MSP vs ITSM)
  # For MSP mode, agent groups always belong to the global workspace
  # For ITSM mode, use the provided workspace_id or legacy group path
  def generate_agent_group_link(args)
    WorkspaceStrategies::Helpers::AgentGroup.fetch(
      'agent_group_link_url',
      group_id: args[:id],
      group_name: args[:name],
      workspace_id: args[:workspace_id],
      agent_groups_path: method(:agent_groups_path),
      group_path: method(:group_path)
    )
  end

	def construct_modern_ui_url(module_name, id, current_tab = nil)
		url = "/a/#{module_name}/#{id}"
		current_tab ? "#{url}?current_tab=#{current_tab}" : url
	end

	def change_risk_react_link(path, workspace_id, name)
		href = url_generator(path, react_route: true, workspace_id: workspace_id)
		"<a target='_blank' rel='noopener' href='#{href}'>#{name}</a>"
	end
end
