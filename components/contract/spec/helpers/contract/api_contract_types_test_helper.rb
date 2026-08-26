module Contract::ApiContractTypesTestHelper
  include GroupHelper

  def contract_types_index_pattern(contract_types_array)
    contract_types_list = []
    contract_types_array.each do |contract_type|
      contract_types_list << contract_type_pattern(contract_type)
    end
    {
      contract_types: contract_types_list
    }
  end
  def contract_type_pattern(contract_type)
    {
        id: contract_type.contract_type_id,
        name: contract_type.name,
        description: contract_type.description,
        needs_approval: contract_type.approval_required,
        is_default: contract_type.is_default,
        created_at: contract_type.created_at,
        updated_at: contract_type.updated_at
    }
  end

  def build_access_control_items
    stub_access_control
    @no_manage_configuration_privilege_role = create_role({ name: "no_manage_configuration_privilege_role", privilege_list: [:view_contracts] })
    @no_manage_configuration_agent = add_test_agent(@account, {user_roles_attributes: [{role_id: @no_manage_configuration_privilege_role.id}]})
  end
end
