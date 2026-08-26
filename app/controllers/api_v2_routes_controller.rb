# frozen_string_literal: true
class ApiV2RoutesController < ApplicationController
	include ApplicationHelper
	skip_before_action :check_privilege
	before_action :check_agent_access
	before_action :check_business_agent_access, if: -> { User.current.business_agent? }
	before_action :set_current_workspace, :check_user_workspace, if: :workspace_module?
	verify_workspace_access! mod: :admin, if: -> { %i[surveys credentials workflow_execution_logs business_rules].include?(params['controller_name'].to_sym) }
	before_action :check_business_workspace_access
	before_action :set_selected_tab
	before_action :validate_bs_rule_clone, if: -> { !Account.current.old_sandbox? && %w(service_request_business_rules business_rules change_business_rules business_rule_configs).include?(params['controller_name']) && params['action_name'] == 'clone' }

	WORKSPACE_SUPPORTED_MODULES = ['/admin/credentials', '/admin/surveys', '/admin/business_rules', 'admin/change_business_rules', '/admin/service_request_business_rules', '/admin/support_channels', '/admin/workflow_execution_logs', 'admin/problem_business_rules', 'admin/ticket_task_business_rules', 'admin/change_task_business_rules', 'admin/problem_task_business_rules'] + ::ApplicationConcern::GLOBAL_MODULES
	BUSINESS_AGENT_UNACCESSIBLE = ['admin/change_business_rules', '/admin/freshdesk', 'admin/problem_business_rules'].freeze
	BUSINESS_WORKSPACE_UNACCESSIBLE = ['admin/change_business_rules', 'admin/problem_business_rules'].freeze
	TASK_BUSINESS_RULES = %w[admin/ticket_task_business_rules admin/change_task_business_rules admin/problem_task_business_rules].freeze

	def route
	end

	private

		def set_selected_tab
			if request.fullpath.include?("/cmdb/applications")
				@selected_tab = :software
			elsif request.fullpath.include?("/itil/maintenance_windows") || request.fullpath.include?("/itil/blackout_windows")
				flash[:notice] = t(:'flash.general.access_denied') and return redirect_to safe_send(Helpdesk::ACCESS_DENIED_ROUTE) unless privilege?(:manage_change_lifecycle, nil, options: {check_for_any_workspace: true})
				request.filtered_parameters["controller_name"] = "change_window"
			elsif request.fullpath.include?("/admin/vendor_fields")
     flash[:notice] = t(:'flash.general.access_denied') and return redirect_to safe_send(Helpdesk::ACCESS_DENIED_ROUTE) unless privilege?(:manage_configuration_settings) && current_account.features_included?(:cmdb)
				request.filtered_parameters["controller_name"] = "vendor_fields"
				@selected_tab = :admin
			elsif request.fullpath.include?("/admin/time_sheet_fields")
     flash[:notice] = t(:'flash.general.access_denied') and return redirect_to safe_send(Helpdesk::ACCESS_DENIED_ROUTE) unless (privilege?(:admin_tasks) || privilege?(:manage_fields_and_tags)) && current_account.features_included?(:timesheets)
				request.filtered_parameters["controller_name"] = "time_sheet_fields"
				@selected_tab = :admin
			elsif request.fullpath.include?("/admin/client_fields")
				flash[:notice] = t(:'flash.general.access_denied') and return redirect_to safe_send(Helpdesk::ACCESS_DENIED_ROUTE) unless privilege?(:admin_tasks) || privilege?(:manage_fields_and_tags)
				request.filtered_parameters["controller_name"] = "client_fields"
				@selected_tab = :admin
			elsif request.fullpath.include?("/admin/application_fields")
     flash[:notice] = t(:'flash.general.access_denied') and return redirect_to safe_send(Helpdesk::ACCESS_DENIED_ROUTE) unless privilege?(:manage_configuration_settings) && current_account.features_included?(:cmdb)
				request.filtered_parameters["controller_name"] = "application_fields"
				@selected_tab = :admin
			elsif request.fullpath.include?("/admin/purchase_order_fields")
				flash[:notice] = t(:'flash.general.access_denied') and return redirect_to safe_send(Helpdesk::ACCESS_DENIED_ROUTE) unless privilege?(:admin_tasks) && current_account.features_included?(:purchase_order)
				request.filtered_parameters["controller_name"] = "purchase_order_fields"
				@selected_tab = :admin
			elsif request.fullpath.include?("/itil/cab_meetings")
				raise ActionController::RoutingError, "Access Denied" unless current_account.cab_meeting_enabled?
				flash[:notice] = t(:'flash.general.access_denied') and return redirect_to safe_send(Helpdesk::ACCESS_DENIED_ROUTE) unless privilege?(:manage_change_lifecycle, nil, options: {check_for_any_workspace: true})
				request.filtered_parameters["controller_name"] = "change_window"
			elsif request.fullpath.include?('/admin/workflow_execution_logs')
				flash[:notice] = t(:'flash.general.access_denied') and return redirect_to safe_send(Helpdesk::ACCESS_DENIED_ROUTE) unless privilege?(:manage_dispatch_rules) || privilege?(:manage_alert_workflows)
				request.filtered_parameters["controller_name"] = "workflow_execution_logs"
				@selected_tab = :admin
			elsif request.fullpath.include?("/admin/business_rules")
				flash[:notice] = t(:'flash.general.access_denied') and return redirect_to safe_send(Helpdesk::ACCESS_DENIED_ROUTE) unless privilege?(:manage_dispatch_rules, nil, options: {check_for_any_workspace: true}) && current_account.business_rules_enabled?
				@selected_tab = :admin
			elsif request.fullpath.include?("/admin/service_request_business_rules")
				@selected_tab = :admin
				flash[:notice] = t(:'flash.general.access_denied') and return redirect_to safe_send(Helpdesk::ACCESS_DENIED_ROUTE) if params[:workspace_id] == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s || Workspace.current.try(:display_id) == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
			elsif TASK_BUSINESS_RULES.any? { |task_br_path| request.fullpath.include?(task_br_path) }
				@selected_tab = :admin
				flash[:notice] = t(:'flash.general.access_denied') and return redirect_to safe_send(Helpdesk::ACCESS_DENIED_ROUTE) if invalid_ws_for_task_business_rule(params[:workspace_id])
			elsif request.fullpath.include?("/admin/orchestration_center")
				flash[:notice] = t(:'flash.general.access_denied') and return redirect_to safe_send(Helpdesk::ACCESS_DENIED_ROUTE) unless privilege?(:admin_tasks) && (current_account.workflow_apps? || current_account.workflow_orchestration?)
				@selected_tab = :admin
			elsif request.fullpath.include?('/admin/saas_management')
				flash[:notice] = t(:'flash.general.access_denied') and return redirect_to safe_send(Helpdesk::ACCESS_DENIED_ROUTE) unless privilege?(:admin_tasks) && SubscriptionPlan::SAAS_MANAGEMENT_PLANS.key?(current_account.subscription.plan_id)
				@selected_tab = :admin
			elsif request.fullpath.include?("/admin/surveys")
				@selected_tab = :admin
				has_survey_privilege = Account.current.csat_survey_serv? ? privilege?(:view_surveys) : privilege?(:manage_customer_satisfaction_surveys)
				flash[:notice] = t(:'flash.general.access_denied') and return redirect_to safe_send(Helpdesk::ACCESS_DENIED_ROUTE) unless has_survey_privilege
				redirect_to "/ws/#{Workspace.current.display_id}/a/admin/surveys" if Account.current.csat_survey_serv?
			elsif request.fullpath.include?("/admin/credentials")
				@selected_tab = :admin
				flash[:notice] = t(:'flash.general.access_denied') and return redirect_to safe_send(Helpdesk::ACCESS_DENIED_ROUTE) unless privilege?(:manage_credentials)
			else
				@selected_tab = :admin
			end
		end

		def workspace_module?
			WORKSPACE_SUPPORTED_MODULES.any? { |mod| request.fullpath.include?(mod) }
		end

		def check_business_agent_access
			unaccessible = BUSINESS_AGENT_UNACCESSIBLE.any? { |mod| request.fullpath.include?(mod) }
			flash[:notice] = t(:'flash.general.access_denied') and return redirect_to safe_send(Helpdesk::ACCESS_DENIED_ROUTE) if unaccessible
		end

		def check_business_workspace_access
			unaccessible = BUSINESS_WORKSPACE_UNACCESSIBLE.any? { |mod| request.fullpath.include?(mod) }
			flash[:notice] = t(:'flash.general.access_denied') and return redirect_to safe_send(Helpdesk::ACCESS_DENIED_ROUTE) if unaccessible && Workspace.current&.business_workspace?
		end

		def validate_bs_rule_clone
			bs_rule = Account.current.business_rules.find(params['id'])
			restricted_placeholder_fields = bs_rule.extract_restricted_user_fields_from_bs_rule
			return unless restricted_placeholder_fields.present? && !User.current.privilege?(:manage_restricted_field_group_placeholders)
			flash[:error] = t('admin.workflow.restricted_fields_present', restricted_fields: restricted_placeholder_fields.uniq.join(', '))
			redirect_back(fallback_location: root_path)
		end

		def invalid_ws_for_task_business_rule(current_workspace_id)
			expected_workspace_id = Workspace.single_workspace_mode ? Workspace.primary_workspace.display_id : Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
			params[:workspace_id] != expected_workspace_id.to_s || Workspace.current.try(:display_id) != expected_workspace_id
		end
end
