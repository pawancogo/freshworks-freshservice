class Problem::ProblemDrop < Itil::ItilModuleDrop

	include Rails.application.routes.url_helpers

	delegate :workspace, to: :actual_source

	def initialize(source)
		super source
	end

	def parent_change
		@source.list_changes(skip_multiple: true)
	end

	def impact
		@source.impact_name
	end

	def dueby
		in_user_time_zone(@source.due_by)
	end

	def dueby_iso
		date_in_iso(@source.due_by)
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

	def url
		host, protocol = resolved_host_and_protocol(
			fallback_host: @source.account.host,
			fallback_protocol: @source.url_protocol
		)
		itil_problem_url(@source, host: host, protocol: protocol)
	end

	def portal_url
		host, protocol = resolved_host_and_protocol(
			fallback_host: get_portal_host,
			fallback_protocol: get_portal_protocol
		)
		itil_problem_url(@source, host: host, protocol: protocol)
	end

	def attachments
	    @source.attachments
	end

	def incident
		@source.list_incidents
	end

	def solution
		@source.solution.description if @source.solution
	end

	def workaround
		@source.workaround.description if @source.workaround
	end

	def last_note
		@source.notes.newest_first.first.try(:body_html)
	end

end
