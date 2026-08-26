module Contract::ApiContractTypeFieldsTestHelper
  def contract_type_fields_index_pattern(fields_array, channel = false)
    contract_type_fields_list = []
    fields_array.each do |contract|
      contract_type_fields_list << contract_type_fields_pattern(contract, channel)
    end
    {
      contract_type_fields: contract_type_fields_list
    }
  end

  def contract_type_fields_pattern(field, channel = false)
    payload = {
        label: field.label,
        required: field.required,
        name: field.name,
        visible_in_renewal: field.visible_in_renewal,
        default_field: field.default_field?,
        data_type: field.data_type_value,
        field_type: field.field_type_value,
        created_at: channel ? field.created_at : field.created_at.utc.iso8601,
        updated_at: channel ? field.updated_at : field.updated_at.utc.iso8601
    }
    payload[:choices] = field.choices if field.field_type == 'custom_dropdown'
    payload
  end

  def create_contract_type(options = {})
    contract_type = FactoryBot.build(:cmdb_contract_type)
    contract_type.approval_required = options[:approval_required] || false
    contract_type.account_id = @account.id
    contract_type.save!
    contract_type
  end

  def get_default_fields(contract_type_id = Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software])
    Cmdb::ContractTypeField.load_default_fields(Account.current.cmdb_contract_types.find_by(contract_type_id: contract_type_id))
  end
end
