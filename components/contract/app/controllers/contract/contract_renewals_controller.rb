# frozen_string_literal: true
class Contract::ContractRenewalsController < Contract::ApplicationController
  around_replica_for(actions: %i[list_renewals])
  before_action :validate_filter_params, only: [:list_renewals]

  def list_renewals
    load_objects(renewals_scoper.includes(flexifield: :custom_form).order(order_clause))
    render_view(Contract::ContractRenewalBlueprint, @items, 200, construct_options(:renewal_details))
  end

  private

  def validate_filter_params
    params.permit(*Contract::ContractConstants::ASSOCIATED_ASSETS_ALLOWED_PARAMS, [{cname => {}}])
    @filter = FilterValidation.new(params, nil, true)
    render_errors(@filter.errors, @filter.error_options) unless @filter.valid?
  end

  def load_object
    @item = current_account.cmdb_contracts.joins(:renewals).permissible(current_user).find_by(display_id: params[:id])
    log_and_render_404 unless @item
  end

  def feature_name
    if Account.current.itam_powered_from_device42?
      FeatureConstants::ITAM_LICENSES
    else
      FeatureConstants::LICENSES
    end
  end

  def renewals_scoper
    @item.renewals
  end

  def order_clause
    { Contract::ContractConstants::DEFAULT_ORDER_BY => Contract::ContractConstants::DEFAULT_ORDER_TYPE }
  end

  def construct_options(root_name)
    options = @item.software_contract? ? { billing_cycle: Contract::ContractConstants::BILLING_CYCLE_ID_TO_VALUE[@item.billing_cycle].to_s } : {}
    { view: view_name, root: root_name, software_contract: @item.software_contract? }.merge!(options)
  end

  def view_name
    :"public_api_#{@action}"
  end
end
