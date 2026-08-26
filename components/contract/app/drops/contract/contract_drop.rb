class Contract::ContractDrop < BaseDrop

	include Rails.application.routes.url_helpers

	def initialize(source)
		super source
	end

	def contract_id
		@source.contract_id
	end

	def name
		@source.name
	end

	def requester
		@source.requester
	end

	def description
	 	@source.description
	end

	def start_date
		in_user_time_zone(@source.start_date, :short_account_date)
	end

	def end_date
		in_user_time_zone(@source.end_date, :short_account_date)
	end

	def url
		host, protocol = resolved_host_and_protocol(
			fallback_host: @source.account.host,
			fallback_protocol: @source.url_protocol
		)
		cmdb_contract_url(@source, host: host, protocol: protocol)
	end

	def portal_url
		host, protocol = resolved_host_and_protocol(
			fallback_host: get_portal_host,
			fallback_protocol: get_portal_protocol
		)
		cmdb_contract_url(@source, host: host, protocol: protocol)
	end

	def reason
		@source.comments
	end
end
