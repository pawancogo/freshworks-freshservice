# frozen_string_literal: true
module Asset::AssetLoadObjectsHelper
  private

  def asset_records
    if filter_assets_v1?
      # This is for backward compatability. Remove query param support code if not used by any customer.
      Rails.logger.info "Filtering assets using query param for account_id: #{Account.current.id}, query: #{params[:query]}"
      return filter_asset_v1_results
    end
    return filter_asset_v2_results if filter_assets_v2?
    return search_asset_results if search_assets?
    return search_and_filter_asset_results if search_and_filter_assets?
    return filter_asset_with_product_results if filter_assets_with_product?
    results_from_db
  end

  def filter_asset_v1_results
    fq_builder = Freshquery::Builder.new.query do |builder|
                   builder[:account_id]    = current_account.id
                   builder[:context]       = :filter_asset_api
                   builder[:current_page]  = page
                   builder[:types]         = ['configitem']
                   builder[:es_models]     = es_models
                   builder[:es_params]     = es_params
                   builder[:query] = params[:query]
                 end
    response = fq_builder.response
    if response.valid?
      response.items
    else
      render_errors(response.errors, response.error_options) and return
    end
  end

  def filter_asset_v2_results
    if @asset_filter.filter
      Asset::AssetSearchWithFilter.filter(@asset_filter.filter).results(search_and_filter_options)
    else
      Asset::AssetSearchWithFilter.query_hash(@query_hash).results(search_and_filter_options)
    end
  end

  def search_asset_results
    Asset::AssetSearchWithFilter.search(@asset_filter.search).results(search_and_filter_options)
  end

  def search_and_filter_asset_results
    Asset::AssetSearchWithFilter.search(@asset_filter.search).filter(@asset_filter.filter).results(search_and_filter_options)
  end

  def filter_asset_with_product_results
    product_id = params[:query].split(':')[1]
    scoper.active.joins('INNER JOIN cmdb_ci_level_0_fields ON cmdb_ci_level_0_fields.account_id=cmdb_config_items.account_id AND cmdb_ci_level_0_fields.config_item_id = cmdb_config_items.id').where(' cmdb_config_items.roots_ref_id = ? AND cmdb_ci_level_0_fields.bigint_ci_01=?' , Cmdb::CmdbConstants::CI_TYPES[:consumable], product_id).order(get_order_clause).paginate(page: page, per_page: per_page)
  end

  def results_from_db
    if Account.current.sre_asset_list_force_index?
      scoper.use_index(:idx_ci_items_on_acnt_id_wrkspace_id_del_disable_disp_desc).permissible(current_user).preload(asset_preloads).joins(join_clause).where(get_conditions).order(get_order_clause).paginate(page: page, per_page: per_page)
    else
      scoper.permissible(current_user).preload(asset_preloads).joins(join_clause).where(get_conditions).order(get_order_clause).paginate(page: page, per_page: per_page)
    end
  end

  def search_and_filter_options
    {
      page: page,
      per_page: per_page,
      include: params[:include],
      trashed: params[:trashed],
      uuid: request.uuid,
      channel_api: channel_api?,
      sort_by: params[:order_by],
      sort_direction: params[:order_type]
    }
  end

  def filter_assets_with_product?
    params[:query].present? && params[:query].include?('product_id:') && params[:source].present?
  end

  def filter_assets_v1?
    params[:query].present? && params[:source].nil?
  end

  def search_assets?
    params[:search].present? && params[:filter].nil?
  end

  def filter_assets_v2?
    (params[:filter].present? || params[:query_hash].present?) && params[:search].nil?
  end

  def search_and_filter_assets?
    params[:search].present? && params[:filter].present?
  end
end
