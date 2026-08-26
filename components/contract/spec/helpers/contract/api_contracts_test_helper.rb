module Contract::ApiContractsTestHelper
  include GroupHelper

  def contracts_index_pattern(contracts_array)
    contracts_list = []
    contracts_array.each do |contract|
      contracts_list << contracts_pattern(contract)[:contract]
    end
    {
      contracts: contracts_list
    }
  end

  def contracts_pattern(contract, type = Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software])
    payload = {
      contract: {
        id: contract.display_id || nil,
        name: contract.name,
        description: contract.description,
        contract_number: contract.contract_id,
        vendor_id: contract.vendor_id,
        contract_type_id: contract.contract_type,
        visible_to_id: contract.group_id,
        cost: contract.cost.to_f,
        approver_id: contract.approver_id,
        start_date: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
        end_date: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
        status: Contract::ContractConstants::STATUS_VALUES[contract.status].parameterize.underscore,
        auto_renew: contract.auto_renew,
        notify_expiry: contract.notify_expiry,
        notify_before: contract.notify_before,
        notify_to: contract.to_emails,
        future_contract_id: contract.current_renewal&.id || nil,
        has_associated_assets: (contract.contract_items.count > 0) ? true : false,
        has_attachments: contract.attachments.present?,
        expiry_notified: contract.expiry_notified,
        requester_id: contract.requester_id,
        delegatee_id: contract.delegatee_id,
        custom_fields: contract.custom_field,
        created_at: contract.created_at,
        updated_at: contract.updated_at
      }
    }
    if type == Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software]
      payload[:contract][:software_id] = contract.application_id
      payload[:contract][:license_type] = Contract::ContractConstants::LICENSE_TYPE_VALUES[contract.license_type].parameterize.underscore
      payload[:contract][:license_key] = contract.license_key
      payload[:contract][:billing_cycle] = Contract::ContractConstants::BILLING_CYCLE_ID_TO_VALUE[contract.billing_cycle].to_s
      payload[:contract][:item_cost_details] = contract.current_data.renewal_items_hash_v2
    end
    payload
  end

  def build_contract_access_control_items
    stub_access_control
    @no_view_contracts_role = create_role({ name: "no_view_contracts_role", privilege_list: [:manage_configuration_settings] })
    @no_contracts_agent = add_test_agent(@account, {user_roles_attributes: [{role_id: @no_view_contracts_role.id}]})
    @view_contracts_role = create_role({ name: "view_contracts_role", privilege_list: [:view_contracts] })

    @privileged_group  = create_group(@account, {name: "Contracts View Group"})
    @unprivileged_group = create_group(@account, {name: "Contracts Edit Group"})
    @member_group = create_group(@account, {name: "Contracts Member Group"})
    @groups = [@privileged_group.id, @unprivileged_group.id, @member_group.id]

    @view_spec_group_agent = add_test_agent(@account, { member_of: [@privileged_group.id, @unprivileged_group.id], user_roles_attributes: [{role_id: @view_contracts_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: @privileged_group.id}] })
    @view_member_group_agent = add_agent(@account, { member_of: @groups, user_roles_attributes: [{role_id: @view_contracts_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups']}] })
  end

  def create_contract_params(params = {})
    contract_name = params[:contract_name] || "#{Faker::Lorem.words(number: 2).join()}"
    contract_id = params[:contract_id] || "#{Faker::Lorem.words(number: 2).join()}_#{SecureRandom.hex(4)}"
    contract_type_id = params[:type] || Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software]
    vendor_id = params[:vendor_id] || Account.current.itil_vendors.first.id
    visible_to = params[:visible_to] || Group.first.id
    cost = params[:cost] || rand(500..4000)
    approver_id = params[:approver_id] || User.first.id
    start_date = "#{DateTime.now.utc.iso8601}"
    end_date = "#{rand(1.year.to_i).seconds.from_now.utc.iso8601}"
    notify_before = params[:notify_before] || 10
    to_emails = []
    to_emails = params.try(:[], :to_emails) || to_emails << Faker::Internet.email
    contract = {
      name: contract_name,
      contract_number: contract_id,
      contract_type_id: contract_type_id,
      vendor_id: vendor_id,
      visible_to_id: visible_to,
      cost: cost,
      approver_id: approver_id,
      start_date: start_date,
      end_date: end_date,
      auto_renew: true,
      notify_expiry: true,
      notify_before: notify_before,
      notify_to: to_emails
    }
    contract.merge!(workspace_id: params[:workspace_id]) if params[:workspace_id].present?
    contract
  end

  def associated_assets_index_pattern(assets_array)
    assets_list = []
    assets_array.each do |asset|
      assets_list << associated_assets_pattern(asset)
    end
    {
      associated_assets: assets_list
    }
  end

  def associated_assets_pattern(asset)
    payload = {
      id: asset.id || nil,
      display_id: asset.display_id || nil,
      name: asset.name,
      description: asset.description,
      asset_type_id: asset.ci_type_id,
      impact: Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_KEY[asset.impact],
      usage_type: Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY[asset.usage_type],
      asset_tag: asset.asset_tag,
      user_id: asset.user_id,
      department_id: asset.department_id,
      location_id: asset.location_id,
      agent_id: asset.agent_id,
      group_id: asset.group_id,
      assigned_on: asset.assigned_on,
      created_at: asset.created_at.utc.iso8601,
      updated_at: asset.updated_at.utc.iso8601
    }
    payload
  end

  def attachments_index_pattern(attachments_array)
    attachment_list = []
    attachments_array.each do |attachment|
      attachment_list << attachment_pattern(attachment)
    end
    {
      attachments: attachment_list
    }
  end

  def attachment_pattern(attachment)
    # Pattern runs after get(); signed Expires/Signature can differ by 1s from the response body.
    filename = Regexp.escape(attachment.content_file_name)
    content_type = Regexp.escape(attachment.content_content_type.to_s)
    signed_attachment_url = %r{\Ahttps://[^/]+/\d+/original/#{filename}\?response-content-type=#{content_type}&Expires=\d+&Signature=[^&]+&Key-Pair-Id=[^&]+\z}

    payload = {
      id: attachment.id,
      created_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
      updated_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
      name: attachment.content_file_name,
      attachment_url: signed_attachment_url,
      content_type: attachment.content_content_type,
      has_access: attachment.accessible?,
      size: attachment.content_file_size,
      canonical_url: attachment.canonical_url
    }
    payload
  end

  def factory_bot_asset_instance
    test_ci = FactoryBot.build(:cmdb_config_item,
                                name: Faker::Name.name,
                                description: ('description of asset ' + Faker::Name.name),
                                impact: Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:medium],
                                ci_type_id: Cmdb::CiType.first.id,
                                user_id: User.first.id,
                                account_id: @account.id)
    test_ci.workspace_id = Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    test_ci.save!
    test_ci
  end
end
