account = Account.current
unless account.itam_powered_from_device42?
  user = account.users.find_by(email: Helpdesk::EMAIL[:default_requester_email])
  system_user = account.system_user_from_cache
  vendor = account.itil_vendors.find_by(name: "Apple")
  unless account.cloned_account?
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
    end
    contract = Cmdb::Contract.find_by(name: "Sample Apple Contract")
    contract.current_data.requester_id = system_user.id
    contract.current_data.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active]
    contract.current_data.save
  end
end
