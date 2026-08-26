class Release::ReleaseDrop < Itil::ItilModuleDrop

	include Rails.application.routes.url_helpers

	delegate :workspace, to: :actual_source

	def initialize(source)
		super source
	end

    def type
    	@source.rel_type_name
    end

	def url
		host, protocol = resolved_host_and_protocol(
			fallback_host: @source.account.host,
			fallback_protocol: @source.url_protocol
		)
		itil_release_url(@source, host: host, protocol: protocol)
	end

	def portal_url
		host, protocol = resolved_host_and_protocol(
			fallback_host: get_portal_host,
			fallback_protocol: get_portal_protocol
		)
		itil_release_url(@source, host: host, protocol: protocol)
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
end
