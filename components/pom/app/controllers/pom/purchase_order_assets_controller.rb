# frozen_string_literal: true
class Pom::PurchaseOrderAssetsController < Pom::PurchaseOrderAssociationsController
  def index
    load_objects
    asset_state_map
    filtered_asset if(params[:product_id].present?)
    render_association({view: blueprint_name, root: root_name, states: @states}, 200)
  end

  private

  def filtered_asset
    @items = @items.where('cmdb_ci_level_0_fields.bigint_ci_01=?', params['product_id'])
  end

  def blueprint_name
    :asset_public_api_index
  end

  def root_name
    :assets
  end

  def type_name
    :asset
  end

  def scoper
    @purchase_order.assets
  end

  def validate_filter_params(additional_fields = [])
    super(%w[product_id])
  end

  def load_objects
    @items  = @purchase_order.assets.includes(:location)
      .joins("INNER JOIN cmdb_ci_level_0_fields ON cmdb_ci_level_0_fields.account_id=cmdb_config_items.account_id AND cmdb_ci_level_0_fields.config_item_id = cmdb_config_items.id AND cmdb_ci_level_0_fields.roots_ref_id in (#{Cmdb::CmdbConstants::CI_TYPES[:hardware]}, #{Cmdb::CmdbConstants::CI_TYPES[:consumable]})")
      .select('cmdb_config_items.*, cmdb_ci_level_0_fields.datetime_ci_01 as acquisition_date, cmdb_ci_level_0_fields.integer_ci_01 as status')
      .order(:roots_ref_id)
      .paginate(page: params[:page], per_page: params[:per_page])
  end

  def asset_state_map
    @states = current_account.ci_asset_states.order_by_position.where(['deleted=false']).map { |state| {state.state_id => (state.is_default ? Cmdb::CiTypeFieldValues.translate_state_name(state, Cmdb::CmdbHelper::DEFAULT_CI_ASSET_STATES) : state.name)} }.reduce(:merge)
  end
end
