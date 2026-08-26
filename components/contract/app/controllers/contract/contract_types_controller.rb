# frozen_string_literal: true
class Contract::ContractTypesController < Contract::ApplicationController
  include ReadsToSlave
  include GlobalOnlyModuleValidationConcern

  def index
    load_objects(scoper.order(order_clause))
    render_view(Contract::ContractTypeBlueprint, @items, 200, construct_options(:contract_types))
  end

  private

  def admin_module
    true
  end

  def feature_name
    if Account.current.itam_powered_from_device42?
      FeatureConstants::ITAM_LICENSES
    else
      FeatureConstants::LICENSES
    end
  end

  def scoper
    current_account.cmdb_contract_types
  end

  def view_name
    :"public_api_#{action_name}"
  end

  def construct_options(root_name)
    {view: view_name, root: root_name}
  end

  def order_clause
    { Contract::ContractConstants::CONTRACT_TYPES_DEFAULT_ORDER_BY => Contract::ContractConstants::CONTRACT_TYPES_DEFAULT_ORDER_TYPE }
  end
end
