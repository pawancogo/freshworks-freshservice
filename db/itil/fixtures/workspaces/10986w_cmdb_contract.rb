account = Account.current
workspace_id = Current.workspace_creation_seeding[:workspace_id]
vendor = account.itil_vendors.find_by(name: 'Apple')
if workspace_id.to_i == Workspace::PRIMARY_WORKSPACE_DISPLAY_ID && vendor.present? && !account.itam_powered_from_device42?
	user = account.users.find_by(email: Helpdesk::EMAIL[:default_requester_email])
	system_user = account.system_user_from_cache

	Cmdb::Contract.seed(:account_id, :contract_id, true) do |contract|
		contract.account_id = account.id

		contract.current_data_attributes = {
			approver_id: user.try(:id),
			start_date: Time.zone.now.to_date,
			end_date: Time.zone.now.to_date + 1.year,
			cost: 6990
		}
		contract.vendor_id = vendor.id
		contract.contract_type = Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]
		contract.name = "Sample Apple Contract"
		contract.contract_id = "CNTR-1"
		contract.workspace_id = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
	end
	contract = Cmdb::Contract.find_by(name: "Sample Apple Contract")
	contract.current_data.requester_id = system_user.id
	contract.current_data.status = Cmdb::Contract::STATUS_KEYS_BY_TOKEN[:active]
	contract.current_data.save
end
