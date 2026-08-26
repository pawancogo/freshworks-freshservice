module Helpdesk::SlaPoliciesHelper
	include Itil::RouteHelper

	DEFAULT_SLA_SECONDS = 900 #Default time for sla - 15 minutes
	SECONDS_IN_MINUTE = 60
	SECONDS_IN_HOUR = 3600
	SECONDS_IN_DAY = 86400
	SECONDS_IN_MONTH = 2592000

  def response_time_options
    return Helpdesk::SlaDetail::RESPONSETIME_OPTIONS if !current_account.premium?
    Helpdesk::SlaDetail::PREMIUM_TIME_OPTIONS + Helpdesk::SlaDetail::RESPONSETIME_OPTIONS
  end

  def resolution_time_options
  	return Helpdesk::SlaDetail::RESOLUTIONTIME_OPTIONS if !current_account.premium?
    Helpdesk::SlaDetail::PREMIUM_TIME_OPTIONS+ Helpdesk::SlaDetail::RESOLUTIONTIME_OPTIONS
  end

  def escalation_time_options
    (current_account.premium? ? Helpdesk::SlaPolicy.escalation_premium_time_options :
    	Helpdesk::SlaPolicy.escalation_time_options)
  end

	def groups
		(current_account.groups || {}).map { |group| [CGI.unescapeHTML(group.name), group.id] }
	end
	alias_method :group_id_list, :groups

	def sources
		Helpdesk::TicketSource.active_source_choices_by_id.map(&:reverse)
	end
	alias_method :source_list, :sources

	def ticket_types
		current_account.ticket_type_values.collect { |c| [ c.value, c.value ] }
	end
	alias_method :ticket_type_list, :ticket_types

	def get_value seconds, select_field=false
		seconds = DEFAULT_SLA_SECONDS unless seconds.present?
		seconds = seconds.to_f # For enabling decimal division
		if !(seconds/SECONDS_IN_MONTH).zero? and (seconds/SECONDS_IN_MONTH) % 1 == 0
			return SECONDS_IN_MONTH if select_field
			return (seconds/SECONDS_IN_MONTH).to_i
		elsif !(seconds/SECONDS_IN_DAY).zero? and (seconds/SECONDS_IN_DAY) % 1 == 0
			return SECONDS_IN_DAY if select_field
			return (seconds/SECONDS_IN_DAY).to_i
		elsif !(seconds/SECONDS_IN_HOUR).zero? and (seconds/SECONDS_IN_HOUR) % 1 == 0
			return SECONDS_IN_HOUR if select_field
			return (seconds/SECONDS_IN_HOUR).to_i
		elsif !(seconds/SECONDS_IN_MINUTE).zero? and (seconds/SECONDS_IN_MINUTE) % 1 == 0
			return SECONDS_IN_MINUTE if select_field
			return (seconds/SECONDS_IN_MINUTE).to_i
		end
	end

	def get_sla_time(unit, value_in_seconds)
		value_in_seconds/Helpdesk::SlaDetail::TIME_UNITS[unit]
	end

	def sla_options
		Helpdesk::SlaDetail.sla_options
	end

	def form_partial(form_object)
		render(:partial => "/itil/sla_policies/form", :locals => { :f => form_object })
	end

	def success_feature_buttons
		""
	end

	def failure_feature_buttons
		options = current_user.privilege?(:manage_account) ? {tag: :a, href: resource_locator('sla_policies', :index) } : {tag: :p}
    link_to t('common.policy_new'), "javascript:;", href: options[:href], class: "pull-right btn locked tooltip",
    	disabled: "disabled", title: t('non_covered_feature_error').html_safe
	end
  
  def service_items
    feature?(:service_catalog) ? current_account.catalog_items.sla_items.active.visible.collect { |item| [item.name, item.id] } : []
  end
  alias_method :requested_parent_catalog_item_list, :service_items

  def service_categories
    feature?(:service_catalog) ? current_account.catalog_categories.visible.collect {|category| [category.name, category.id]} : []
  end
  alias_method :requested_parent_catalog_category_list, :service_categories

  def get_sla_min_response_time(in_minutes = false)
    min_time_in_seconds = current_account.get_sla_min_response_time
    min_time_in_seconds = !min_time_in_seconds.nil? ? min_time_in_seconds.to_i : Helpdesk::SlaDetail::SECONDS_RANGE[:fifteen_mins_in_seconds]
    in_minutes ? min_time_in_seconds / SECONDS_IN_MINUTE : min_time_in_seconds
  end

  def get_email_notification_status
	begin
		notification = {}
		agent_notifications = Hash[Workspace.current.email_notifications.where(notification_type: [Itil::EmailNotification::RESOLUTION_TIME_SLA_VIOLATION, Itil::EmailNotification::FIRST_RESPONSE_SLA_VIOLATION]).collect { |notify| [notify.notification_type, notify.agent_notification] }]
		notification['resolution_sla'] = agent_notifications.dig(Itil::EmailNotification::RESOLUTION_TIME_SLA_VIOLATION)
		notification['first_response_sla'] = agent_notifications.dig(Itil::EmailNotification::FIRST_RESPONSE_SLA_VIOLATION)
		notification['email_notifications_link'] = "/ws/#{Workspace.current.display_id}/admin/email_notifications"
		notification
	rescue
		{}
	end
  end

	def ola_parent_entities
		entities = [
			{
				key: I18n.t("js_translations.workflow_apps.ticket"),
				value: "ticket"
			}
		]
		unless User.current.business_agent? || !Workspace.current.itil_enabled?
			entities.concat([
			{
				key: I18n.t("js_translations.workflow_apps.problem"),
				value: "problem"
			},
			{
				key: I18n.t("js_translations.workflow_apps.change"),
				value: "change"
			},
			{
				key: I18n.t("js_translations.workflow_apps.release"),
				value: "release"
			}])
		end
		entities
	end
end
