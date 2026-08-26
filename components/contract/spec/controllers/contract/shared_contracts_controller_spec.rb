# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.shared_examples 'contracts_create' do
  it('with valid params and assets - lease contract') do
    asset_name1, asset_name2 = "#{Faker::Lorem.words(number: 1).join}", "#{Faker::Lorem.words(number: 1).join}"
    asset_type_id = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:services]).id
    user1 = add_new_user(@account)
    asset1 = create_config_item(name: asset_name1, user_id: user1.id, ci_type_id: asset_type_id)
    asset2 = create_config_item(name: asset_name2, user_id: user1.id, ci_type_id: asset_type_id)
    associated_asset_ids = (([] << asset1.display_id) << asset2.display_id)
    @params[:associated_asset_ids] = associated_asset_ids
    post(:create, construct_params(@params))
    assert_response(201)
    contract = Cmdb::Contract.find_by(contract_id: @params[:contract_number])
    expect(contract).to_not(be_nil)
    expected_contract = contracts_pattern(contract, Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease])
    match_json(expected_contract)
    expect(contract.asset_ids.sort).to(eq(associated_asset_ids.sort))
  end

  it('with valid params and assets - maintenance contract') do
    asset_name1, asset_name2 = "#{Faker::Lorem.words(number: 1).join}", "#{Faker::Lorem.words(number: 1).join}"
    asset_type_id = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:services]).id
    user1 = add_new_user(@account)
    asset1 = create_config_item(name: asset_name1, user_id: user1.id, ci_type_id: asset_type_id)
    asset2 = create_config_item(name: asset_name2, user_id: user1.id, ci_type_id: asset_type_id)
    associated_asset_ids = (([] << asset1.display_id) << asset2.display_id)
    @params[:contract_type_id] = Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance]
    @params[:associated_asset_ids] = associated_asset_ids
    post(:create, construct_params(@params))
    assert_response(201)
    contract = Cmdb::Contract.find_by(contract_id: @params[:contract_number])
    expect(contract).to_not(be_nil)
    expected_contract = contracts_pattern(contract, Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance])
    match_json(expected_contract)
    expect(contract.asset_ids).to match_array(associated_asset_ids)
  end

  it('with valid params and assets - warranty contract') do
    associated_asset_ids = create_assets
    @params[:contract_type_id] = Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:warranty]
    @params[:associated_asset_ids] = associated_asset_ids
    post(:create, construct_params(@params))
    assert_response(201)
    contract = Cmdb::Contract.find_by(contract_id: @params[:contract_number])
    expect(contract).to_not(be_nil)
    expected_contract = contracts_pattern(contract, Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:warranty])
    match_json(expected_contract)
    expect(contract.asset_ids).to match_array(associated_asset_ids)
  end

  it('with form data in header') do
    file = fixture_file_upload('attachment.txt', 'plain/text', :binary)
    file2 = fixture_file_upload('image33kb.jpg', 'image/jpg')
    @params[:attachments] = [file, file2]
    asset_name1, asset_name2 = "#{Faker::Lorem.words(number: 1).join}", "#{Faker::Lorem.words(number: 1).join}"
    asset1 = create_config_item(name: asset_name1, ci_type_id: Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:services]).id)
    asset2 = create_config_item(name: asset_name2, ci_type_id: Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:services]).id)
    associated_asset_ids = (([] << asset1.display_id) << asset2.display_id)
    @params[:associated_asset_ids] = ["#{asset1.display_id}, #{asset2.display_id}"]
    allow_any_instance_of(DataTypeValidator).to(receive(:valid_type?).and_return(true))
    @request.env['CONTENT_TYPE'] = 'multipart/form-data'
    post(:create, construct_params(@params))
    assert_response(201)
    contract = Cmdb::Contract.find_by(contract_id: @params[:contract_number])
    expect((Cmdb::Contract.last.attachments.count == 2)).to(be_truthy)
    expect(contract.asset_ids).to match_array(associated_asset_ids)
  end

  it('with associated assets using form data') do
    asset_name1, asset_name2 = "#{Faker::Lorem.words(number: 1).join}", "#{Faker::Lorem.words(number: 1).join}"
    asset_type_id = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:services]).id
    user1 = add_new_user(@account)
    asset1 = create_config_item(name: asset_name1, user_id: user1.id, ci_type_id: asset_type_id)
    asset2 = create_config_item(name: asset_name2, user_id: user1.id, ci_type_id: asset_type_id)
    associated_asset_ids = (([] << asset1.display_id) << asset2.display_id)
    @params[:associated_asset_ids] = ["#{asset1.display_id}, #{asset2.display_id}"]
    @request.env['CONTENT_TYPE'] = 'multipart/form-data'
    post(:create, construct_params(@params))
    assert_response(201)
    contract = Cmdb::Contract.find_by(contract_id: @params[:contract_number])
    expect(contract).to_not(be_nil)
    expected_contract = contracts_pattern(contract, Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease])
    match_json(expected_contract)
    expect(contract.asset_ids).to match_array(associated_asset_ids)
  end

  it('with invalid asset ids') do
    max_item_id = Cmdb::ConfigItem.maximum(:id).to_i
    @params[:associated_asset_ids] = [(max_item_id + 100), (max_item_id + 101)]
    post(:create, construct_params(@params))
    assert_response(400)
    match_json([bad_request_error_pattern('associated_asset_ids', "These Asset IDs do not exist : #{@params[:associated_asset_ids]}", code: :invalid_field)])
  end

  it('without line items - software contract') do
    app = create_application
    @params[:contract_type_id] = Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software]
    @params[:software_id] = app.id
    @params[:license_type] = 'volume'
    @params[:billing_cycle] = 'one_time'
    @params[:license_key] = "#{Faker::Lorem.words(number: 2).join}"
    default_line_item = {}
    default_line_item['item_name'] = ''
    default_line_item['count'] = 1
    default_line_item['comments'] = ''
    default_line_item['cost'] = 0.0
    default_line_item['pricing_model'] = Contract::ContractConstants::PRICING_MODEL_TOKEN_BY_KEYS[1].to_s
    post(:create, construct_params(@params))
    assert_response(201)
    contract = Cmdb::Contract.find_by(contract_id: @params[:contract_number])
    expect(contract).to_not(be_nil)
    expected_contract = contracts_pattern(contract)
    match_json(expected_contract)
    expect(([] << default_line_item)).to(eq(JSON.parse(response.body)['contract']['item_cost_details'].map do |j|
      j.slice!(*%w[id created_at updated_at])
    end))
  end

  it('with custom fields') do
    cf_text = create_custom_field_for_contract_type(Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease], field_name: 'tex', position: 1)
    cf_dropdown = create_custom_field_for_contract_type(Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease], field_type: 'custom_dropdown', column_name: 'cf_str02', field_name: 'dropdown_new', position: 2)
    cf_check = create_custom_field_for_contract_type(Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease], field_type: 'custom_checkbox', column_name: 'cf_boolean01', field_name: 'check', position: 3)
    choices = create_contract_type_custom_field_choices(cf_dropdown, [{ value: 'first', position: 1, name: 'First' }, { value: 'second', position: 2, name: 'Second' }])
    @params[:custom_fields] = {}
    @params[:custom_fields][cf_text.name] = 'Test'
    @params[:custom_fields][cf_dropdown.name] = choices.first[:value]
    @params[:custom_fields][cf_check.name] = true
    post(:create, construct_params(@params))
    assert_response(201)
    contract = Cmdb::Contract.find_by(contract_id: @params[:contract_number])
    expect(contract).to_not(be_nil)
    match_json(contracts_pattern(contract, Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]))
  end

  it('with duplicate contract number') do
    contract = create_license({contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]})
    @params[:contract_number] = contract.contract_id
    post(:create, construct_params(@params))
    assert_response(400)
    match_json([bad_request_error_pattern('contract_number', 'with same Contract Number already exists.', code: :invalid_value)])
  end

  it('with valid params - software contract') do
    app = create_application
    @params[:contract_type_id] = Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software]
    @params[:software_id] = app.id
    @params[:license_type] = 'volume'
    @params[:billing_cycle] = 'one_time'
    @params[:license_key] = "#{Faker::Lorem.words(number: 2).join}"
    line_item_hash = { item_name: ("#{Faker::Lorem.words(number: 2).join}"), pricing_model: 'fixed', cost: rand((500..4000)), comments: ("#{Faker::Lorem.words(number: 2).join}"), count: rand((1..10)) }
    @params[:item_cost_details] = [line_item_hash]
    post(:create, construct_params(@params))
    assert_response(201)
    contract = Cmdb::Contract.find_by(contract_id: @params[:contract_number])
    expect(contract).to_not(be_nil)
    expected_contract = contracts_pattern(contract)
    match_json(expected_contract)
  end

  it('with null date values and cost') do
    @params[:contract_type_id] = Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software]
    @params.merge!(software_id: create_application.id, license_type: 'volume', billing_cycle: 'one_time', start_date: nil, end_date: nil, notify_expiry: false, auto_renew: false)
    @params.delete(:cost)
    post(:create, construct_params(@params))
    assert_response(201)
    contract = @account.cmdb_contracts.find_by(name: @params[:name])
    expect(contract.start_date).to(be_nil)
    expect(contract.end_date).to(be_nil)
    expect(0.0).to(eq(contract.cost))
  end

  it('with invalid count - software contract') do
    app = create_application
    @params[:contract_type_id] = Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software]
    @params[:software_id] = app.id
    @params[:license_type] = 'volume'
    @params[:billing_cycle] = 'one_time'
    @params[:license_key] = "#{Faker::Lorem.words(number: 2).join}"
    line_item_hash = { item_name: ("#{Faker::Lorem.words(number: 2).join}"), pricing_model: 'per_unit', cost: rand((500..4000)), comments: ("#{Faker::Lorem.words(number: 2).join}"), count: -1 }
    @params[:item_cost_details] = [line_item_hash]
    post(:create, construct_params(@params))
    assert_response(400)
    match_json([bad_request_error_pattern('count', 'Unlimited count is allowed only for fixed and one_time pricing models', code: :invalid_value)])
  end

  it('with invalid values') do
    post(:create, construct_params(invalid_field: 'invalid_value'))
    assert_response(400)
    match_json([bad_request_error_pattern('invalid_field', :invalid_field, code: :invalid_field)])
  end

  it('invalid custom fields') do
    post(:create, construct_params(custom_fields: ({ invalid_custom_field: 'invalid' })))
    assert_response(400)
    match_json([bad_request_error_pattern('custom_fields', :invalid_field, code: :invalid_field)])
  end

  it('invalid data type') do
    post(:create, construct_params(name: 1, description: 1, approver_id: 'a', contract_type_id: '3', start_date: 1, end_date: 1, vendor_id: 'a', contract_number: '1', item_cost_details: '1', custom_fields: '1', visible_to_id: '1', auto_renew: '1', notify_expiry: '1', notify_before: '1', notify_to: '1', start_date: '1', end_date: 'a', cost: '1', approver_id: '1', attachments: '1', custom_fields: 'a', software_id: 'a'))
    assert_response(400)
    match_json([bad_request_error_pattern('custom_fields', :invalid_field, code: :invalid_field)])
  end

  it('without contract feature') do
    begin
      @account.features.contract.destroy
      post(:create, controller_params)
      assert_response(403)
    ensure
      @account.make_current.features.contract.create
    end
  end

  it('with no mandatory fields') do
    post(:create, construct_params({}))
    assert_response(400)
    match_json([bad_request_error_pattern('name', :missing_field, code: :missing_field), bad_request_error_pattern('vendor_id', :missing_field, code: :missing_field), bad_request_error_pattern('cost', :missing_field, code: :missing_field), bad_request_error_pattern('contract_number', :missing_field, code: :missing_field), bad_request_error_pattern('contract_type_id', :missing_field, code: :missing_field)])
  end

  it('mandatory fields with notify exp') do
    post(:create, construct_params(notify_expiry: true))
    assert_response(400)
    match_json([bad_request_error_pattern('name', :missing_field, code: :missing_field), bad_request_error_pattern('vendor_id', :missing_field, code: :missing_field), bad_request_error_pattern('cost', :missing_field, code: :missing_field), bad_request_error_pattern('notify_before', :missing_field, code: :missing_field), bad_request_error_pattern('end_date', :missing_field, code: :missing_field), bad_request_error_pattern('notify_to', :missing_field, code: :missing_field), bad_request_error_pattern('contract_number', :missing_field, code: :missing_field), bad_request_error_pattern('contract_type_id', :missing_field, code: :missing_field)])
  end

  it('with no mandatory fields - software contract') do
    cmdb_contract_type = @account.cmdb_contract_types.find(3)
    cmdb_contract_type.approval_required = false
    cmdb_contract_type.save
    post(:create, construct_params(contract_type_id: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software]))
    assert_response(400)
    match_json([bad_request_error_pattern('name', :missing_field, code: :missing_field), bad_request_error_pattern('vendor_id', :missing_field, code: :missing_field), bad_request_error_pattern('contract_number', :missing_field, code: :missing_field), bad_request_error_pattern('software_id', :missing_field, code: :missing_field)])
  end

  it('with invalid attachment extensions') do
    begin
      whitelist_attachment_extension(['.pdf'])
      file = fixture_file_upload('image33kb.jpg', 'image/jpg')
      @params[:attachments] = [file]
      asset = create_config_item(name: "#{Faker::Lorem.words(number: 1).join}", ci_type_id: Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:services]).id)
      @params[:associated_asset_ids] = ["#{asset.display_id}"]
      allow_any_instance_of(DataTypeValidator).to(receive(:valid_type?).and_return(true))
      @request.env['CONTENT_TYPE'] = 'multipart/form-data'
      post(:create, construct_params(@params))
      assert_response(400)
      match_json([bad_request_error_pattern('attachments', 'is invalid', code: :invalid_value)])
    ensure
      clear_whitelist_attachment_extension
    end
  end

  it('with valid attachment extensions') do
    begin
      whitelist_attachment_extension(['.jpg'])
      file = fixture_file_upload('image33kb.jpg', 'image/jpg')
      @params[:attachments] = [file]
      asset = create_config_item(name: "#{Faker::Lorem.words(number: 1).join}", ci_type_id: Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:services]).id)
      associated_asset_ids = ([] << asset.display_id)
      @params[:associated_asset_ids] = ["#{asset.display_id}"]
      allow_any_instance_of(DataTypeValidator).to(receive(:valid_type?).and_return(true))
      @request.env['CONTENT_TYPE'] = 'multipart/form-data'
      post(:create, construct_params(@params))
      assert_response(201)
      contract = Cmdb::Contract.find_by(contract_id: @params[:contract_number])
      expect((Cmdb::Contract.last.attachments.count == 1)).to(be_truthy)
      expect(contract.asset_ids).to(eq(associated_asset_ids))
    ensure
      clear_whitelist_attachment_extension
    end
  end
end

RSpec.shared_examples 'contracts_update' do
  it('custom contract with custom fields') do
    contract_type = create_contract_type
    create_all_custom_field_for_contract_type(contract_type.id)
    new_vendor = create_itil_vendor
    group = create_group(@account)
    test_contract = create_license(name: 'Contr_test', contract_id: ("Contr_#{Time.now.to_i}"), contract_type: contract_type.contract_type_id, vendor_id: new_vendor.id, license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:volume], group_id: group.id, cost: 10, start_date: Date.yesterday, end_date: Time.zone.today, approver_id: Account.current.users.first.id, notify_expiry: true, notify_before: 10, notify_to: (['abc@gmail.com']), auto_renew: true, custom_fields: ({ cf_date: '2020-10-10', cf_url: 'https://google.com', cf_phone: '90110091', cf_dropdown: 'first', cf_number: 10, cf_checkbox: true, cf_multi_line_text: 'multi line 1', cf_single_line_text: 'line1' }))
    new_group = create_group(@account)
    updated_data = { name: 'Contr_test_updated', cntr_id: 'contract id updated', vendor_id: new_vendor.id, group_id: new_group.id, cost: 200, start_date: '2020-11-11', end_date: '2021-10-10', notify_exp: false, auto_renew: false }
    updated_cust_fields = { cf_date: '2020-11-11', cf_url: 'https://abc.com', cf_phone: '90110092', cf_dropdown: 'second', cf_number: 20, cf_checkbox: false, cf_multi_line_text: 'multi line 1 updated', cf_single_line_text: 'line1_updated' }
    params = { id: test_contract.display_id, name: updated_data[:name], contract_number: updated_data[:cntr_id], vendor_id: updated_data[:vendor_id], visible_to_id: updated_data[:group_id], cost: updated_data[:cost], start_date: updated_data[:start_date], end_date: updated_data[:end_date], notify_expiry: updated_data[:notify_exp], custom_fields: ({ cf_date: updated_cust_fields[:cf_date], cf_url: updated_cust_fields[:cf_url], cf_phone: updated_cust_fields[:cf_phone], cf_dropdown: updated_cust_fields[:cf_dropdown], cf_number: updated_cust_fields[:cf_number], cf_checkbox: updated_cust_fields[:cf_checkbox], cf_multi_line_text: updated_cust_fields[:cf_multi_line_text], cf_single_line_text: updated_cust_fields[:cf_single_line_text] }) }
    put(:update, construct_params(params))
    exp = JSON.parse(response.body)['contract']
    assert_response(200)
    expect(updated_data[:name]).to(eq(exp['name']))
    expect(updated_data[:cntr_id]).to(eq(exp['contract_number']))
    expect(updated_data[:auto_renew]).to(eq(exp['auto_renew']))
    expect(updated_data[:notify_exp]).to(eq(exp['notify_expiry']))
    expect(updated_data[:vendor_id]).to(eq(exp['vendor_id']))
    expect(updated_data[:cost]).to(eq(exp['cost']))
    expect(updated_data[:group_id]).to(eq(exp['visible_to_id']))
    expect(updated_data[:start_date].to_date).to(eq(exp['start_date'].to_date))
    expect(updated_data[:end_date].to_date).to(eq(exp['end_date'].to_date))
    expect(updated_cust_fields[:cf_date].to_date).to(eq(exp['custom_fields']['cf_date'].to_date))
    expect(updated_cust_fields[:cf_url]).to(eq(exp['custom_fields']['cf_url']))
    expect(updated_cust_fields[:cf_phone]).to(eq(exp['custom_fields']['cf_phone']))
    expect(updated_cust_fields[:cf_dropdown]).to(eq(exp['custom_fields']['cf_dropdown']))
    expect(updated_cust_fields[:cf_number]).to(eq(exp['custom_fields']['cf_number']))
    expect(updated_cust_fields[:cf_checkbox]).to(eq(exp['custom_fields']['cf_checkbox']))
    expect(updated_cust_fields[:cf_multi_line_text]).to(eq(exp['custom_fields']['cf_multi_line_text']))
    expect(updated_cust_fields[:cf_single_line_text]).to(eq(exp['custom_fields']['cf_single_line_text']))
  end

  it('with no cost and dates for software') do
    cntr_name = "cntr_#{Time.now.to_i}"
    contract = create_license(application_id: create_application.id, name: cntr_name)
    put(:update, construct_params(id: contract.display_id, start_date: nil, end_date: nil, cost: nil))
    assert_response(200)
    expect(@account.cmdb_contracts.find_by(name: cntr_name)).to_not(be_nil)
  end

  it('software contract') do
    contract = create_license(name: 'Contr_test', contract_id: ("Contr_#{Time.now.to_i}"), contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:volume], license_key: 'key', billing_cycle: Contract::ContractConstants::BILLING_CYCLE_ID_TO_VALUE.key(:annual), application_id: create_application.id)
    updated_data = { license_key: 'key updated', billing_cycle: 'quarterly', application_id: create_application.id }
    params = { id: contract.display_id, license_key: updated_data[:license_key], billing_cycle: updated_data[:billing_cycle], software_id: updated_data[:application_id] }
    put(:update, construct_params(params))
    expected_resp = JSON.parse(response.body)['contract']
    assert_response(200)
    expect(updated_data[:license_key]).to(eq(expected_resp['license_key']))
    expect(updated_data[:billing_cycle]).to(eq(expected_resp['billing_cycle']))
    expect(updated_data[:application_id]).to(eq(expected_resp['software_id']))
  end

  it('with invalid id') do
    put(:update, construct_params(id: -1))
    assert_response(404)
  end

  it('with invalid field') do
    contract = create_license(application_id: create_application.id)
    put(:update, construct_params(id: contract.display_id, invalid: 'a'))
    assert_response(400)
    match_json(description: 'Validation failed', errors: ([bad_request_error_pattern('invalid', :invalid_field, message: 'Unexpected/invalid field in request')]))
  end

  it('contract type and license type') do
    contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], application_id: create_application.id)
    put(:update, construct_params(id: contract.display_id, contract_type_id: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease], license_type: 'trial'))
    assert_response(400)
    match_json(description: 'Validation failed', errors: ([bad_request_error_pattern('contract_type_id', :cannot_update_type), bad_request_error_pattern('license_type', :cannot_update_license_type)]))
  end

  it('to change status to draft') do
    contract = create_license({contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], application_id: create_application.id})
    contract.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
    user = add_agent(@account)
    put(:update, construct_params(id: contract.display_id, approver_id: user.id))
    assert_response(200)
    contract.reload
    expect(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:draft]).to(eq(contract.status))
  end

  it('with count less than allocated') do
    line_item1 = 'line_item1'
    contract = create_license({contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], application_id: create_application.id, current_data_attributes: ({ renewal_items_attributes: ([{ name: line_item1, item_count: 1, cost: 10 }]) })})
    contract.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
    contract.application_users.create(user_id: Account.current.users.first.id, application_id: contract.cmdb_application.id)
    line_item_id = contract.current_data.renewal_items.find_by(name: line_item1)&.id
    put(:update, construct_params(id: contract.display_id, item_cost_details: ([{ id: line_item_id, count: 0 }])))
    assert_response(200)
  end

  it('for associated assets') do
    asset_disp_ids = []
    asset_db_ids = []
    3.times do
      item = create_config_item
      (asset_disp_ids << item.display_id)
      (asset_db_ids << item.id)
    end
    contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease], current_data_attributes: ({ item_ids: asset_db_ids[(0..1)] }))
    put(:update, construct_params(id: contract.display_id, associated_asset_ids: asset_disp_ids[(1..2)]))
    assert_response(200)
    contract.reload
    expect([asset_db_ids[1], asset_db_ids[2]]).to(eq(contract.config_items.map(&:id)))
  end

  it('for contract line items') do
    line_item1, line_item2 = 'line_item1', 'line_item2'
    contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], application_id: create_application.id, current_data_attributes: ({ renewal_items_attributes: ([{ name: line_item1, item_count: 1, cost: 10 }]) }))
    first_line_item = contract.current_data.renewal_items.find_by(name: line_item1)
    updated_count, new_count = 20, 30
    put(:update, construct_params(id: contract.display_id, item_cost_details: ([{ id: first_line_item.id, count: updated_count }, { item_name: line_item2, count: new_count }])))
    assert_response(200)
    contract.reload
    first_line_item.reload
    expect(20).to(eq(first_line_item.item_count))
    expect(30).to(eq(contract.current_data.renewal_items.find_by(name: line_item2).item_count))
  end

  it('without contract feature') do
    begin
      @account.features.contract.destroy
      contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], application_id: create_application.id)
      put(:update, construct_params(id: contract.display_id))
      assert_response(403)
    ensure
      @account.make_current.features.contract.create
    end
  end

  it('without contracts feature - submit for approval') do
    begin
      contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance])
      @account.make_current.features.contract.destroy
      put(:update, construct_params(id: contract.display_id, operation: 'submit-for-approval'))
      assert_response(403)
    ensure
      @account.make_current.features.contract.create
    end
  end

  it('submit for approval') do
    contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance])
    put(:update, construct_params(id: contract.display_id, operation: 'submit-for-approval'))
    assert_response(200)
    expect(response.body).to(eq(''))
    contract = Cmdb::Contract.find_by(id: contract.id)
    expect(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending]).to(eq(contract.status))
  end

  it('submit for approval failure') do
    contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance])
    allow_any_instance_of(Cmdb::Contract).to(receive(:save).and_return(false))
    put(:update, construct_params(id: contract.display_id, operation: 'submit-for-approval'))
    assert_response(400)
  end

  it('submit for approval invalid id') do
    put(:update, construct_params(id: Cmdb::Contract.maximum(:id).to_i + 1, operation: 'submit-for-approval'))
    assert_response(404)
  end

  it('submit for approval diff status') do
    contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance])
    contract.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending])
    put(:update, construct_params(id: contract.display_id, operation: 'submit-for-approval'))
    assert_response(400)
    expect(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending]).to(eq(contract.status))
    match_json(description: 'Validation failed', errors: ([bad_request_error_pattern(:base, "#{contract.name.camelize}'s current status modified. Contracts in draft status alone can be submitted for approval.", code: :invalid_value)]))
  end

  it('submit for approval no approver') do
    contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], application_id: Cmdb::Application.first.id, current_data_attributes: ({ approver_id: '' }))
    contract.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending])
    put(:update, construct_params(id: contract.display_id, operation: 'submit-for-approval'))
    assert_response(400)
    match_json(description: 'Validation failed', errors: ([bad_request_error_pattern(:base, 'Contracts without approver cannot be submitted for approval.', code: :invalid_value)]))
  end

  it('check contracts feature approval') do
    begin
      contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance])
      @account.make_current.features.contract.destroy
      put(:update, construct_params(id: contract.display_id, operation: 'submit-for-approval'))
      assert_response(403)
    ensure
      @account.make_current.features.contract.create
    end
  end

  it('invalid approval request operation') do
    contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance])
    put(:update, construct_params(id: contract.display_id, operation: 'invalid-operation'))
    assert_response(400)
    match_json(request_error_pattern(:invalid_contract_operation))
  end

  it('approve') do
    admin = add_test_agent(@account, role: Role.find_by(name: SpecConstants::SUPERVISOR).id)
    login_as(admin)
    contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance], current_data_attributes: ({ approver_id: admin.id }))
    contract.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending])
    put(:update, construct_params(id: contract.display_id, operation: 'approve'))
    assert_response(200)
    expect(response.body).to(eq(''))
    contract = Cmdb::Contract.find_by(id: contract.id)
    expect(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active]).to(eq(contract.status))
  end

  it('approve invalid id') do
    put(:update, construct_params(id: Cmdb::Contract.maximum(:id).to_i + 1, operation: 'approve'))
    assert_response(404)
  end

  it('approve different status') do
    admin = add_test_agent(@account, role: Role.find_by(name: SpecConstants::SUPERVISOR).id)
    login_as(admin)
    contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance], current_data_attributes: ({ approver_id: admin.id }))
    put(:update, construct_params(id: contract.display_id, operation: 'approve'))
    assert_response(400)
    match_json(description: 'Validation failed', errors: ([bad_request_error_pattern(:base, 'Contracts can be approved or rejected only if they are in Pending status.', code: :invalid_value)]))
  end

  it('reject invalid id') do
    put(:update, construct_params(id: Cmdb::Contract.maximum(:id).to_i + 1, operation: 'reject'))
    assert_response(404)
  end

  it('reject reason blank') do
    admin = add_test_agent(@account, role: Role.find_by(name: SpecConstants::SUPERVISOR).id)
    login_as(admin)
    contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance], current_data_attributes: ({ approver_id: admin.id }))
    contract.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending])
    put(:update, construct_params(id: contract.display_id, operation: 'reject', reason_to_reject: ''))
    assert_response(400)
    match_json(description: 'Validation failed', errors: ([bad_request_error_pattern(:reason_to_reject, 'It should not be blank as this is a mandatory field', code: :invalid_value)]))
  end

  it('reject no param') do
    admin = add_test_agent(@account, role: Role.find_by(name: SpecConstants::SUPERVISOR).id)
    login_as(admin)
    contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance], current_data_attributes: ({ approver_id: admin.id }))
    contract.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending])
    put(:update, construct_params(id: contract.display_id, operation: 'reject'))
    assert_response(400)
    match_json(description: 'Validation failed', errors: ([bad_request_error_pattern(:reason_to_reject, 'This field cannot be empty', code: :invalid_value)]))
  end

  it('reject invalid param') do
    admin = add_test_agent(@account, role: Role.find_by(name: SpecConstants::SUPERVISOR).id)
    login_as(admin)
    contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance], current_data_attributes: ({ approver_id: admin.id }))
    contract.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending])
    put(:update, construct_params(id: contract.display_id, operation: 'reject'))
    assert_response(400)
    match_json(description: 'Validation failed', errors: ([bad_request_error_pattern(:reason_to_reject, 'This field cannot be empty', code: :invalid_value)]))
  end

  it('reject different status') do
    admin = add_test_agent(@account, role: Role.find_by(name: SpecConstants::SUPERVISOR).id)
    login_as(admin)
    contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance], current_data_attributes: ({ approver_id: admin.id }))
    put(:update, construct_params(id: contract.display_id, operation: 'reject', reason_to_reject: ("#{Faker::Lorem.sentence(word_count: 3)}")))
    assert_response(400)
    match_json(description: 'Validation failed', errors: ([bad_request_error_pattern(:base, 'Contracts can be approved or rejected only if they are in Pending status.', code: :invalid_value)]))
  end

  it('reject') do
    admin = add_test_agent(@account, role: Role.find_by(name: SpecConstants::SUPERVISOR).id)
    login_as(admin)
    contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance], current_data_attributes: ({ approver_id: admin.id }))
    contract.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending])
    put(:update, construct_params(id: contract.display_id, operation: 'reject', reason_to_reject: ("#{Faker::Lorem.sentence(word_count: 3)}")))
    assert_response(200)
    expect(response.body).to(eq(''))
    contract = Cmdb::Contract.find_by(id: contract.id)
    expect(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:rejected]).to(eq(contract.status))
  end
end

RSpec.shared_examples 'contracts_associated_assets' do
  it('2xx') do
    associated_assets = []
    5.times do
      asset = factory_bot_asset_instance
      (associated_assets << asset)
    end
    contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance], contract_items_attributes: ({ item_ids: associated_assets.map(&:id).join(',') }))
    get(:associated_assets, construct_params(id: contract.display_id))
    assert_response(200)
    match_json(associated_assets_index_pattern(associated_assets))
  end

  it('without assets') do
    contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance])
    get(:associated_assets, construct_params(id: contract.display_id))
    assert_response(200)
    associated_assets_response = JSON.parse(response.body)['associated_assets']
    expect([]).to(eq(associated_assets_response))
  end

  it('with invalid id') do
    get(:associated_assets, construct_params(id: (Cmdb::Contract.maximum(:id).to_i + 1000)))
    assert_response(404)
  end

  it('with not allowed params') do
    contract = create_license(contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance])
    get(:associated_assets, construct_params(id: contract.display_id, order_by: 'id'))
    assert_response(400)
    match_json(description: 'Validation failed', errors: ([bad_request_error_pattern(:order_by, 'Unexpected/invalid field in request', code: :invalid_field)]))
  end
end
