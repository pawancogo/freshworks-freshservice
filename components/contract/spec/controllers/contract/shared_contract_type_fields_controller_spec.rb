# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.shared_examples 'contract_type_fields_2xx' do |channel_api|
  context '2xx' do
    it('software contract type') do
      software_contract_field = create_custom_field_for_contract_type(Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software])
      fields = get_default_fields + [software_contract_field]
      get(:fields, construct_params(id: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software]))
      assert_response(200)
      match_json(contract_type_fields_index_pattern(fields, channel_api))
    end

    it('lease contract type') do
      lease_field = create_custom_field_for_contract_type(Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease])
      fields = get_default_fields(Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]) + [lease_field]
      get(:fields, construct_params(id: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]))
      assert_response(200)
      match_json(contract_type_fields_index_pattern(fields, channel_api))
    end

    it('warranty contract type') do
      lease_field = create_custom_field_for_contract_type(Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:warranty])
      fields = get_default_fields(Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:warranty]) + [lease_field]
      get(:fields, construct_params(id: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:warranty]))
      assert_response(200)
      match_json(contract_type_fields_index_pattern(fields, channel_api))
    end

    it('with invalid params') do
      get(:fields, construct_params(id: (Cmdb::ContractTypeField.maximum(:id).to_i + 100)))
      assert_response(404)
    end

    it('contract type fields for custom contract') do
      begin
        contract_type = create_contract_type
        custom_field = create_custom_field_for_contract_type(contract_type.id)
        fields = get_default_fields(contract_type.contract_type_id) + [custom_field]
        get(:fields, construct_params(id: contract_type.contract_type_id))
        assert_response(200)
        match_json(contract_type_fields_index_pattern(fields, channel_api))
      ensure
        contract_type.destroy
      end
    end
  end
end

RSpec.shared_examples 'contract_type_fields_pagination' do
  context '#pagination' do
    it('with valid params') do
      fields = get_default_fields
      get(:fields, construct_params(id: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], per_page: 2, page: 2))
      assert_response(200)
      match_json(contract_type_fields: contract_type_fields_index_pattern(fields, true)[:contract_type_fields][(2..3)])
    end

    it('pagination invalid per page param') do
      get(:fields, construct_params(id: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], per_page: -5, page: 2))
      assert_response(400)
      match_json(description: 'Validation failed', errors: ([bad_request_error_pattern(:per_page, 'It should be a Positive Integer less than or equal to 100', code: :invalid_value)]))
    end

    it('pagination invalid page param') do
      get(:fields, construct_params(id: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], per_page: 5, page: -2))
      assert_response(400)
      match_json(description: 'Validation failed', errors: ([bad_request_error_pattern(:page, 'It should be of type Positive Integer', code: :invalid_value)]))
    end
  end
end

RSpec.shared_examples 'contract_type_fields_feature' do
  context '#feature' do
    it('contract feature availability') do
      begin
        Account.current.features.contract.destroy
        get(:fields, construct_params(id: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software]))
        assert_response(403)
      ensure
        Account.current.features.contract.create
      end
    end
  end
end
