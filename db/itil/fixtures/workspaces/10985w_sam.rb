account = Account.current
workspace_id = Current.workspace_creation_seeding[:workspace_id]
if workspace_id.to_i == Workspace::PRIMARY_WORKSPACE_DISPLAY_ID && !account.itam_powered_from_device42?
  system_user = account.system_user_from_cache
  andrea = account.all_users.find_by(email: "andrea@freshservice.com")
  contract_feature_enabled = account.features_included?(:contract)

  APP_CATEGORY = ["IT Service Management", "Office Suite"]

  cmdb_application_category_mapper =  account.cmdb_application_categories.where(name: APP_CATEGORY).pluck(:name, :id).to_h
  itil_vendors_mapper =  account.itil_vendors.where(name: ['Freshworks', 'Microsoft']).pluck(:name, :id).to_h
  def self.apps
    [
      { name: "Freshservice", type: :saas, status: :managed, category: "IT Service Management", publisher: "Freshworks" },
      { name: "Microsoft Office 365", type: :desktop, status: :managed, category: "Office Suite", publisher: "Microsoft" }
    ]
  end

  def self.app_licenses
    [
      { name: "Freshservice Trial License", contract_id: "CNTR-2", license_type: :trial, license_count: 3, cost: 0, expires_after: 18.days, application: "Freshservice", vendor: "Freshworks", item_name: "Agent Licenses Forest Plan" },
      { name: "Microsoft O365 License", contract_id: "CNTR-3", license_type: :volume, license_count: nil, cost: 1000, expires_after: 1.year, application: "Microsoft Office 365", vendor: "Microsoft", item_name: "Office 365 Business Premium" }
    ]
  end

  def self.app_users
    [
      { license: "Freshservice Trial License", application: "Freshservice" },
      { license: "Microsoft O365 License", application: "Microsoft Office 365" }
    ]
  end

  Cmdb::ApplicationCategory.seed_many(
    :account_id,
    :name,
    APP_CATEGORY.map do |cat| {
        account_id: account.id,
        name: cat
    }
    end
  )

  unless Workspace.current.cloned_workspace?
    Cmdb::Application.seed_many(
      :account_id,
      :name,
      apps.map do |app| {
        account_id: account.id,
        name: app[:name],
        application_type: Cmdb::Application::APP_TYPES.key(app[:type]),
        status_id: Cmdb::Application::STATUS_CODES.key(app[:status]),
        category_id: cmdb_application_category_mapper[app[:category]],
        manufacturer_id: itil_vendors_mapper[app[:publisher]],
        user_id: andrea.try(:id),
        workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
      }
      end
    )

    cmdb_application_mapper = account.cmdb_applications.where(name: ['Freshservice', 'Microsoft Office 365']).pluck(:name, :id).to_h

    if contract_feature_enabled
      Cmdb::Contract.seed_many(
      :account_id,
      :contract_id,
      true,
      app_licenses.map do |contract| {
        account_id: account.id,
        name: contract[:name],
        contract_id: contract[:contract_id],
        contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software],
        vendor_id: itil_vendors_mapper[contract[:vendor]],
        application_id: cmdb_application_mapper[contract[:application]],
        license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[contract[:license_type]],
        workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID,
        current_data_attributes:
          {
            cost: contract[:cost],
            start_date: Time.zone.now.to_date,
            end_date: Time.zone.now.to_date + contract[:expires_after],
            approver_id: andrea&.id,
            license_count: contract[:license_count]
          }
        }
        end
      )
      cmdb_contracts_mapper = account.cmdb_contracts.where(name: ['Freshservice Trial License', 'Microsoft O365 License']).pluck(:name, :id).to_h

      app_licenses.each do |license|
        contract = account.cmdb_contracts.find_by(name: license[:name])
        contract.current_data.requester_id = system_user.id
        contract.current_data.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active]
        contract.current_data.save
        # commented can be used after the copy handling removal
        # contract.current_data.renewal_items_attributes = [
        #   {
        #     name: license[:item_name],
        #     item_count: license[:license_count],
        #     cost: license[:cost],
        #     pricing_model: Contract::ContractConstants::PRICING_MODEL_KEYS_BY_TOKEN[:fixed],
        #     allocation_type: Contract::ContractConstants::ALLOCATION_TYPE.key(:limit_users)
        #   }
        # ]
        # below can be removed
        #--start
        renewal_item = contract.current_data.renewal_items.first
        if renewal_item.present?
          renewal_item.name = license[:item_name]
          renewal_item.save
        end
      #--end
      end
    end

    unless andrea.nil?
      Cmdb::ApplicationUser.seed_many(
        :account_id,
        :application_id,
        :user_id,
        app_users.map do |app_user| {
          account_id: account.id,
          application_id: cmdb_application_mapper[app_user[:application]],
          user_id:  andrea.id,
          contract_id: (cmdb_contracts_mapper[app_user[:license]] if contract_feature_enabled),
          allocated_date: Time.zone.now.to_date,
          first_used: Time.zone.now.to_date,
          last_used: Time.zone.now.to_date
          }
        end
      )
    end

    ci = account.config_items.find_by(name: "Andrea's Laptop")
    unless ci.nil?
      Cmdb::ApplicationInstallation.seed(:account_id, :config_item_id) do |app_instl|
      app_instl.account_id = account.id
      app_instl.config_item_id = ci.id
      app_instl.application_id = account.cmdb_applications.find_by(name: "Microsoft Office 365").id
    end
    end
  end
end