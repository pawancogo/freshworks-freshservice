# frozen_string_literal: true

def self.account
  Account.current
end

def self.current_user
  User.current
end

def self.app_licenses
  [
    { name: 'Freshservice Trial License', contract_id: 'CNTR-2', license_type: :trial, license_count: 3, cost: 0, expires_after: 18.days, application: 'Freshservice', vendor: 'Freshworks', item_name: 'Agent Licenses Forest Plan' },
    { name: 'Microsoft O365 License', contract_id: 'CNTR-3', license_type: :volume, license_count: nil, cost: 1000, expires_after: 1.year, application: 'Microsoft Office 365', vendor: 'Microsoft', item_name: 'Office 365 Business Premium' }
  ]
end

unless account.cmdb_contracts.exists? || account.itam_powered_from_device42?

  # Seed Vendor and Address
  vendor = Itil::Vendor.seed(:account_id, :name) do |v|
    v.account_id = account.id
    v.name = 'Apple'
    v.description = ''
  end

  Address.seed(:account_id, :addressable_id) do |a|
    a.first_name = ''
    a.last_name = ''
    a.address1 = '1 Infinite Loop'
    a.address2 = ''
    a.country = 'United States'
    a.state = 'Texas'
    a.city = 'Round Rock'
    a.zip = '78664'
    a.account_id = account.id
    a.addressable_id = vendor.id
    a.addressable_type = 'Itil::Vendor'
  end

  vendor.reload

  # Seed Contract
  contract = Cmdb::Contract.seed(:account_id, :contract_id) do |c|
    c.account_id = account.id
    c.current_data_attributes = {
      approver_id: current_user&.id,
      start_date: Time.zone.now.to_date,
      end_date: Time.zone.now.to_date + 1.year,
      cost: 6990
    }
    c.vendor_id = vendor.id
    c.contract_type = Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]
    c.name = 'Sample Apple Contract'
    c.contract_id = 'CNTR-1'
    c.workspace_id = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
  end

  # Set Contract Requester and Status
  system_user = account.system_user_from_cache
  contract.current_data.requester_id = system_user.id
  contract.current_data.status = Cmdb::Contract::STATUS_KEYS_BY_TOKEN[:active]
  contract.current_data.save

  # Create ITIL vendors and CMDB application mappers
  itil_vendors_mapper = account.itil_vendors.where(name: %w[Freshworks Microsoft]).pluck(:name, :id).to_h
  cmdb_application_mapper = account.cmdb_applications.where(name: ['Freshservice', 'Microsoft Office 365']).pluck(:name, :id).to_h

  # Filter app_licenses to include only contracts with existing ITIL vendor and CMDB application
  valid_contracts = app_licenses.select do |license|
    itil_vendors_mapper[license[:vendor]] && cmdb_application_mapper[license[:application]]
  end

  # Seed valid contracts
  Cmdb::Contract.seed_many(
    :account_id,
    :contract_id,
    true,
    valid_contracts.map do |license|
      {
        account_id: account.id,
        name: license[:name],
        contract_id: license[:contract_id],
        contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software],
        vendor_id: itil_vendors_mapper[license[:vendor]],
        application_id: cmdb_application_mapper[license[:application]],
        license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[license[:license_type]],
        workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID,
        current_data_attributes: {
          cost: license[:cost],
          start_date: Time.zone.now.to_date,
          end_date: Time.zone.now.to_date + license[:expires_after],
          approver_id: current_user&.id,
          license_count: license[:license_count]
        }
      }
    end
  )

  # Update existing contracts
  app_licenses.each do |license|
    contract = account.cmdb_contracts.find_by(name: license[:name])
    next unless contract

    contract.current_data.requester_id = system_user.id
    contract.current_data.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active]
    contract.current_data.save

    renewal_item = contract.current_data.renewal_items.first
    renewal_item&.update(name: license[:item_name]) if renewal_item
  end

end
