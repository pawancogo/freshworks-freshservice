# frozen_string_literal: true
class Contract::ContractTypeFieldsController < Contract::ApplicationController
  include GlobalOnlyModuleValidationConcern

  skip_before_action :before_load_object, :load_object, :after_load_object
  around_replica_for(actions: %i[fields])

  before_action :validate_contract_type
  before_action :validate_filter_params, only: [:fields]

  def fields
    load_fields
    default_fields = Cmdb::ContractTypeField.load_default_fields(@valid_contract_type)
    items = (Contract::ContractTypeFieldBlueprint.render_as_hash(default_fields + @items, construct_options(:contract_type_fields))[:contract_type_fields])
    paginated = paginate_items(items)
    merged_data = { contract_type_fields: paginated }
    @response_data = merged_data
    render '/response', status: :ok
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
    current_account.contract_type_fields
  end

  def view_name
    :"public_api_#{action_name}"
  end

  def construct_options(root_name)
    {view: view_name, root: root_name}
  end

  def validate_contract_type
    @valid_contract_type = current_account.cmdb_contract_types.find_by(contract_type_id: params[:id])
    log_and_render_404(params[:id]) unless @valid_contract_type
  end

  def order_clause
    { Contract::ContractConstants::CONTRACT_TYPE_FIELDS_DEFAULT_ORDER_BY => Contract::ContractConstants::CONTRACT_TYPE_FIELDS_DEFAULT_ORDER_TYPE }
  end

  def validate_filter_params
    super([{cname => {}}])
  end

  def load_fields
    @items = scoper.includes(:custom_field_choices).where(contract_type_id: @valid_contract_type.id).order(order_clause)
  end
end
