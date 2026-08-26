class Change::ChangeDrop < Itil::ItilModuleDrop

	include Rails.application.routes.url_helpers

	delegate :workspace, to: :actual_source
	
	def initialize(source)
		super source
	end

	def impact
		@source.impact_name
	end

	def risk
	  	@source.risk_type
	end

	def type
	  	@source.change_type_name
	end

	def url
		host, protocol = resolved_host_and_protocol(
			fallback_host: @source.account.host,
			fallback_protocol: @source.url_protocol
		)
		itil_change_url(@source, host: host, protocol: protocol)
	end

	def support_portal_url
		host, protocol = resolved_host_and_protocol(
			fallback_host: @source.portal_host,
			fallback_protocol: @source.url_protocol
		)
		support_change_url(@source, host: host, protocol: protocol)
	end
	
	def original_id
		@source.display_id
 	end

 	def created_on
		@source.created_at
	end

	def portal_url
		host, protocol = resolved_host_and_protocol(
			fallback_host: get_portal_host,
			fallback_protocol: get_portal_protocol
		)
		itil_change_url(@source, host: host, protocol: protocol)
	end

	def approval_status
		@source.approval_status_name
	end

	def planned_start_date
		in_user_time_zone(@source.planned_start_date)
	end

	def planned_end_date
		in_user_time_zone(@source.planned_end_date)
	end

	def planned_start_date_iso
		date_in_iso(@source.planned_start_date)
	end

	def planned_end_date_iso
		date_in_iso(@source.planned_end_date)
	end

	def planned_effort
		@source.planned_effort
	end

	def impacted_service_ids
		@source.config_service_items.pluck(:display_id).join(',')
	end

	def impacted_service_names
		@source.config_service_items.pluck(:name).join(',')
	end

	def before_method(method)
		@planning_details ||= @source.planning_data
		plan = @planning_details["#{method}".to_sym]
		plan.present? ? plan : super
	end

	def due_by_hrs
		in_user_time_zone(@source.due_by, "%I:%M %p")
	end

	def due_by_time
		in_user_time_zone(@source.due_by)
	end
end
