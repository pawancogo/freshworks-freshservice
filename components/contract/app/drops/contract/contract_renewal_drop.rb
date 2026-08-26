class Contract::ContractRenewalDrop < BaseDrop

	include Rails.application.routes.url_helpers

	def initialize(source)
		super source
	end

	def contract_id
		@source.contract_number
	end

	def name
		@source.name
	end

	def description
	 	@source.description
	end

	def renewal_type
		@source.type_name
	end

	def requester
		@source.requester
	end

	def start_date
		in_user_time_zone(@source.start_date.to_date, :short_account_date)
	end

	def end_date
		in_user_time_zone(@source.end_date.to_date, :short_account_date)
	end

	def url
		url_postfix = (@source.renewal_type && @source.status == Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending]) ? '#list_history' : ''
		host, protocol = resolved_host_and_protocol(
			workspace: @source.try(:contract)&.try(:workspace),
			fallback_host: @source.account.host,
			fallback_protocol: @source.url_protocol
		)
		cmdb_contract_url(@source.contract, host: host, protocol: protocol) + url_postfix
	end

	def portal_url
		url_postfix = (@source.renewal_type && @source.status == Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending]) ? '#list_history' : ''
		host, protocol = resolved_host_and_protocol(
			workspace: @source.try(:contract)&.try(:workspace),
			fallback_host: get_portal_host,
			fallback_protocol: get_portal_protocol
		)
		cmdb_contract_url(@source.contract, host: host, protocol: protocol) + url_postfix
	end

	def reason
		@source.comments
	end

	def approver
		@source.approver
	end

end
