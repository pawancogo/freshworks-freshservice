module Contract::ContractsTestHelper
	include GroupHelper
	include Cmdb::CmdbTestHelper

	def construct_licenses(app_id, n, args = {})
		contracts = []
		end_date = Time.now + 3.months
			(1..n).each { |i| 
			contract = create_license({name: Faker::Lorem.characters(number: 40), contract_id: Faker::Lorem.characters(number: 40), contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], application_id: app_id, license_type: ( args[:license_type] || ((i-1)%Contract::ContractConstants::LICENSE_TYPE.length)+1), current_data_attributes: { cost: 100*i, license_count: ( args[:license_count] || i ), end_date: "#{(end_date+i.year).strftime("%Y/%m/%d")}"}})
			contract.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
			contracts << contract
		}
		contracts
	end

	def create_license args = {}
    params = {
      name: args[:name] || "#{Faker::Lorem.words(number: 2).join()}",
      contract_id: args[:contract_id] || "spec-contract-#{SecureRandom.hex(8)}",
      contract_type: args[:contract_type] || Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software],
      vendor_id: args[:vendor_id] || Account.current.itil_vendors.first.id,
      application_id: args[:application_id],
      license_type: args[:license_type] || Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:volume],
      group_id: args[:group_id] || nil,
      notify_expiry: args[:notify_expiry],
      notify_before: args[:notify_before],
      to_emails: args[:to_emails],
      workspace_id: args[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id,
      current_data_attributes: {
                      cntr_type: args[:contract_type] || Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software],
                      status: args[:current_data_attributes].try(:[], :status) || Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:draft],
                      cost: args[:current_data_attributes].try(:[], :cost) || "#{rand(500..4000)}",
                      start_date: args[:current_data_attributes].try(:[], :start_date) || "#{Time.zone.today.strftime("%Y/%m/%d")}",
                      end_date: args[:current_data_attributes].try(:[], :end_date) || "#{1.year.from_now.strftime("%Y/%m/%d")}",
                      approver_id: args[:current_data_attributes].try(:[], :approver_id) || Account.current.users.first.id,
                      license_count: args[:current_data_attributes].try(:[], :license_count),
                      license_key: args[:current_data_attributes].try(:[], :license_key) || "#{Faker::Lorem.words(number: 2).join()}",
                     renewal_items_attributes: args[:current_data_attributes].try(:[], :renewal_items_attributes) || []
                   }
   }
    if args[:d42_vendor_id]
      params[:d42_vendor_id] = args[:d42_vendor_id]
      params.delete(:vendor_id)
    end
    if args[:d42_application_id]
      params[:d42_application_id] = args[:d42_application_id]
      params.delete(:application_id)
    end
    params[:billing_cycle] = (args[:billing_cycle] || Contract::ContractConstants::BILLING_CYCLE_ID_TO_VALUE.key(:one_time) ) if params[:contract_type].eql? Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software]
    params[:contract_items_attributes] = { 'item_ids' => args[:contract_items_attributes][:item_ids] } if args[:contract_items_attributes].try(:[], :item_ids)
    con = Cmdb::Contract.new(params)
    if args[:build_attachments]
      attachments.each do |attachment|
        con.attachments.build(content: attachment[:resource], account_id: @account.id)
      end
    end
    con.save!
    con
	end

  def create_assets
    associated_asset_ids = []
    asset_name1, asset_name2 = "#{Faker::Lorem.words(number: 1).join()}", "#{Faker::Lorem.words(number: 1).join()}"
    asset_type_id = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:services]).id
    user1 = add_new_user(@account)
    asset1 = create_config_item(name: asset_name1, user_id: user1.id, ci_type_id: asset_type_id)
    asset2 = create_config_item(name: asset_name2, user_id: user1.id, ci_type_id: asset_type_id)
    associated_asset_ids << asset1.display_id << asset2.display_id
    associated_asset_ids
  end

	def create_contract_with_diff_statuses app
		contracts_arr = []
		con1 = create_license({contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], application_id: app.id })
		contracts_arr << con1
		con2 = create_license({contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], application_id: app.id })
		con2.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending])
		contracts_arr << con2
		con3 = create_license({contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], application_id: app.id })
		con3.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
		contracts_arr << con3
		contracts_arr
	end

	def contract_pattern(app_id, expected_contract_array=[], private_request = false)
		contract_hash = { "licenses" => [] }
		if private_request
			expected_contract_array.each do |contract|
				contract_hash["licenses"] << {
					"to_emails" => contract.to_emails,
					"description" => contract.description,
					"description_html" => contract.description_html,
					"created_at" => format_date_for_cmdb_app_api(contract.created_at),
					"updated_at" => format_date_for_cmdb_app_api(contract.updated_at),
					"name" => contract.name,
					"contract_id" => contract.contract_id,
					"license_type" => contract.license_type,
					"vendor_id" => contract.vendor_id,
					"contract_type" => contract.contract_type,
					"notify_expiry" => contract.notify_expiry,
					"expiry_notified" => contract.expiry_notified,
					"notify_before" => contract.notify_before,
					"app_id" => app_id,
					"status_id" => contract.status,
					"license_count" => contract.license_count,
					"available_license_count" => contract.license_count - contract.application_users.size,
					"expiry_date" => format_date_for_cmdb_app_api(contract.end_date),
					"id" => contract.display_id
				}
			end
		else
			expected_contract_array.each do |contract|
				contract_hash["licenses"] << {
					"id" => contract.id,
					"contract_id" => contract.contract_id,
          'created_time' => format_date_for_api(contract.created_at),
          'updated_time' => format_date_for_api(contract.updated_at)
				}
			end
		end
		contract_hash
	end

	def create_custom_field_for_contract_type(contract_type,options={})
		custom_field = Cmdb::ContractTypeField.new
		custom_field.account_id = @account.id
		custom_field.contract_type_id = contract_type
		field_name = options[:field_name].presence || "#{Faker::Lorem.characters(number: 30)}"
		custom_field.name = options[:name].presence ? options[:name] : "cf_" + field_name
		custom_field.column_name = options[:column_name] ? options[:column_name] : "cf_str01"
		custom_field.label = options[:label] ? options[:label] : field_name
		custom_field.field_type = options[:field_type] ? options[:field_type] : "custom_text"
		custom_field.position = options[:position] ? options[:position] : 1
    custom_field.required = options[:required].presence
		custom_field.save!
    custom_field
	end

  def create_all_custom_field_for_contract_type(contract_type_id)
    create_custom_field_for_contract_type(contract_type_id, { field_name: 'date', column_name: 'cf_date01', label: 'date', field_type: 'custom_date', position: 1})
    create_custom_field_for_contract_type(contract_type_id, { field_name: 'url', column_name: 'cf_text01', label: 'url', field_type: 'custom_url', position: 2})
    create_custom_field_for_contract_type(contract_type_id, { field_name: 'phone', column_name: 'cf_str01', label: 'phone', field_type: 'custom_phone_number', position: 3})
    dd = create_custom_field_for_contract_type(contract_type_id, { field_name: 'dropdown', column_name: 'cf_str02', label: 'dropdown', field_type: 'custom_dropdown', position: 4})
    create_contract_type_custom_field_choices(dd, [{ value: 'first', position: 1, name: 'first'}, {value: 'second', position: 2, name: 'second'} ])
    create_custom_field_for_contract_type(contract_type_id, { field_name: 'number', column_name: 'cf_int01', label: 'number', field_type: 'custom_number', position: 5})
    create_custom_field_for_contract_type(contract_type_id, { field_name: 'checkbox', column_name: 'cf_boolean01' , label: 'checkbox', field_type: 'custom_checkbox', position: 6})
    create_custom_field_for_contract_type(contract_type_id, { field_name: 'multi_line_text', column_name: 'cf_text02' , label: 'multi_line_text', field_type: 'custom_paragraph', position: 7})
    create_custom_field_for_contract_type(contract_type_id, { field_name: 'single_line_text', column_name: 'cf_str03' , label: 'single_line_text', field_type: 'custom_text', position: 8})
  end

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
				expiry_notified: contract.expiry_notified,
				requester_id: contract.requester_id,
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

	def build_access_control_items
		stub_access_control
		@no_view_contracts_role = create_role({ name: "no_view_contracts_role", privilege_list: [:manage_configuration_settings] })
		@no_contracts_agent = add_test_esm_agent(@account, {user_roles_attributes: [{role_id: @no_view_contracts_role.id}]})
		@view_contracts_role = create_role({ name: "view_contracts_role", privilege_list: [:view_contracts] })

		@privileged_group  = create_group(@account, {name: "Contracts View Group"})
		@unprivileged_group = create_group(@account, {name: "Contracts Edit Group"})
		@member_group = create_group(@account, {name: "Contracts Member Group"})
		@groups = [@privileged_group.id, @unprivileged_group.id, @member_group.id]

		@view_spec_group_agent = add_test_esm_agent(@account, { member_of: [@privileged_group.id, @unprivileged_group.id], user_roles_attributes: [{role_id: @view_contracts_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: @privileged_group.id}] })
		@view_member_group_agent = add_test_esm_agent(@account, { member_of: @groups, user_roles_attributes: [{role_id: @view_contracts_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"]}] })

		@no_manage_configuration_privilege_role = create_role({ name: "no_manage_configuration_privilege_role", privilege_list: [:view_contracts] })
		@no_manage_configuration_agent = add_test_esm_agent(@account, {user_roles_attributes: [{role_id: @no_manage_configuration_privilege_role.id}]})
	end

	def renewals_index_pattern(renewals_array)
		renewals_list = []
		renewals_array.each do |renewal|
			renewals_list << renewals_pattern(renewal)
		end
		{
			renewal_details: renewals_list
		}
	end

	def renewals_pattern(renewal)
		payload = {
      id: renewal.id,
			type: renewal.renewal_type_name,
      history_type: Contract::ContractConstants::PAST_HISTORY_TYPE_MAPPING.fetch(Contract::ContractConstants::HISTORY_KEYS_BY_TOKEN.key(renewal.history_type), Contract::ContractConstants::HISTORY_KEYS_BY_TOKEN.key(renewal.history_type)).to_s,
			approver_id: renewal.approver_id,
			status: renewal.status_name,
			start_date: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
			end_date: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
			custom_fields: renewal.custom_field
			}
		if renewal.contract.software_contract?
      payload[:billing_cycle] = Contract::ContractConstants::BILLING_CYCLE_ID_TO_VALUE[renewal.contract.billing_cycle].to_s
		  payload[:item_cost_details] = renewal.renewal_items_hash_v2
		end
    payload[:cost] = renewal.cost.to_f
		payload
	end

  def attachments(params = {})
    file1 = File.new(Rails.root.join("spec/fixtures/files/attachment.txt"))
    file2 = File.new(Rails.root.join("spec/fixtures/files/facebook.png"))
    [{ resource: file1 }, { resource: file2 }]
  end
end
