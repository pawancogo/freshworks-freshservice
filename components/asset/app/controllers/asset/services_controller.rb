# frozen_string_literal: true

module Asset
  class ServicesController < AssetsController
    # move this to AssetsController when implementing bulk actions for assets
    include Asset::BulkActionsConcern
    include Asset::ServicesFilterHelper

    around_replica_for(actions: %i[index show])
    before_action :validate_services_asset_type
    before_action :validate_params, :sanitize_params, only: [:create, :update]
    before_action :build_object, only: [:create]
    # Redefining the order of before_action here as assign_protected gets called before the services object is built if not redefined.
    before_action :assign_protected, only: [:create, :update]
    before_action :build_attachments, only: [:create, :update], if: :private_api?
    before_action :parse_order_params, only: [:index]
    before_action :load_association_info, if: -> { !ci_base_fields_sort? }
    before_action :set_ci_change_source, only: [:create, :update, :destroy, :restore, :delete_forever]
    after_action :delink_integrations, only: [:destroy], if: -> { response.successful? && Ams.enabled_in_current_account? }

    private

    def fetch_all_services
      query = "(#{Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS.map { |_key, val| "#{ServiceConstants::HEALTH_FIELD}: #{val}" }.join(' OR ')})"
      Asset::AssetSearchWithFilter.query_hash(query).results(search_and_filter_options)
    end

    def parse_order_params
      @order = params[:order_type] || AssetConstants::DEFAULT_ORDER_TYPE
      @order_by = params[:order_by] || AssetConstants::DEFAULT_ORDER_BY
      @order_by = 'ci_type_name' if 'asset_type_id'.eql?(@order_by) # Doing this conversion as ci_type_name is stored in search.
    end

    def scoper
      current_account.config_items.services
    end

    def load_objects
      @items = fetch_items
      load_type_fields_properties(@items) if @items.present? && sideload_options.include?('type_fields')
      add_link_header(page: (page + 1)) if @items.next_page.present?
      add_total_entries(@items.total_entries)
    end

    def permissible_filter_params
      ApiConstants::DEFAULT_INDEX_FIELDS + %w(include trashed search ids filter query_hash)
    end

    def validate_services_asset_type
      @service_ci_type = Cmdb::CiType.services
      render_errors({ asset_type_id: :disabled_service_asset_type }, { code: :bad_request }) and return if @service_ci_type.disabled?
    end

    def validator
      ServiceValidation
    end

    def valid_asset_type_id?
      @ci_type_id = params[cname][:ci_type_id]
      render_errors({ asset_type_id: :datatype_mismatch }, {expected_data_type: Integer}) and return false if @ci_type_id && !@ci_type_id.integer?
      @ci_type_id = @item.ci_type_id if @ci_type_id.blank? && @item.present?
      assign_service_asset_type if @ci_type_id.blank?
      true
    end

    def assign_service_asset_type
      @ci_type_id ||= @service_ci_type.id
      params[cname][:ci_type_id] ||= @ci_type_id
    end

    def valid_asset_type?
      return false unless super
      render_errors({ asset_type_id: :not_service_asset_type }, { ci_type: @ci_type_id }) and return false if !@ci_type.is_services?
      true
    end

    def feature_name
      ServiceConstants.base_services_features
    end

    # Skipping the decorator method defined in the parent class
    def decorator_method
      nil
    end

    def blueprinter_options
      options = if index?
        { root: :services, view: :private_api_services_index, meta: ListMetaBuilder.new(@items) }
      else
        { root: :service, view: :private_api_services_show }
      end
      show_type_fields? ? options.merge!(type_field_render_options) : options
    end

    def type_field_render_options
      {
        type_fields: show_type_fields?,
        level_fields_mapping: @level_fields_mapping
      }
    end

    def location_path
      'service_url'
    end

    def search?
      params[:search].present?
    end

    def filter?
      params[:filter].present?
    end

    def query_hash?
      params[:query_hash].present?
    end

    def fetch_by_ids?
      params[:ids].present?
    end

    def get_search_params
      order_by = Asset::Filters::Constants::ES_SORTABLE_COLUMNS.include?(@order_by) ? @order_by : 'created_at'
      search_params = { sSearch: params[:search], iSortCol_0: order_by, sSortDir_0: @order }
      if params[:query_hash].present?
        workspace_id = params[:query_hash].find { |val| val['condition'] == 'workspace_id' } ['value']
        search_params[:workspace_id] = workspace_id if workspace_id.present?
      end
      search_params
    end

    def fetch_items
      return Cmdb::ConfigItem.search_ci(current_account, @service_ci_type, page, get_search_params, false, nil, per_page) if search?
      @asset_filter.filter.insert(@asset_filter.filter.length, " AND ci_type_id: #{get_ci_type_from_cache(Cmdb::CmdbConstants::CI_TYPES[:services]).id}") if filter? && !@asset_filter.filter.include?('ci_type_id:')
      return (fetch_by_ids? || filter_assets_v2?) ? asset_records : fetch_all_services
      (@order_by == ServiceConstants::HEALTH_FIELD && !filter_assets_v2?) ? fetch_all_services : asset_records
    rescue => e
      Rails.logger.error "Error while fetching services from search: #{e.message}"
      results_from_db
    end

    def search_and_filter_options
      super.tap do |hsh|
        hsh[:sort_by] = @order_by
        hsh[:sort_direction] = @order
        hsh[:fallback] = true # lib/search/v2/query_handler.rb will raise exception if service is down rather than sending empty response if fallback option is true.
      end
    end

    def validate_filter_params
      return super if params[:query_hash].blank?
      @query_hash = JSON.parse(CGI.unescape params[:query_hash])
      params[:query_hash] = @query_hash
      @asset_filter = Asset::ServiceFilterValidation.create(params.merge(cname: cname))
      render_errors(@asset_filter.errors, @asset_filter.error_options) unless @asset_filter.valid?
      @query_hash = construct_filter_params(@query_hash)
    end

    def results_from_db
      scoper.permissible(current_user).preload(asset_preloads)
      .where(get_conditions)
      .joins(join_clause)
      .order(order_clause)
      .paginate(page: page, per_page: per_page)
    end

    def join_clause
      return nil if ci_base_fields_sort?
      table_name = @association_info[:table_name]
      "left join `#{table_name}` on cmdb_config_items.account_id = `#{table_name}`.account_id and cmdb_config_items.#{@association_info[:base_col]} = `#{table_name}`.#{@association_info[:join_col]}"
    end

    def order_clause
      @order_by = "#{@association_info[:table_name]}.#{@association_info[:order_by]}" if @association_info
      @order_by = AssetConstants::DEFAULT_ORDER_BY if ServiceConstants::HEALTH_FIELD.eql?(@order_by) # Db sort won't support type fields. So changing health to default sort order.
      { @order_by => @order }
    end

    def filter_validator
      ServiceFilterValidation
    end

    def ci_base_fields_sort?
      ServiceConstants.sortable_base_fields.include?(@order_by&.to_s)
    end

    def load_association_info
      @association_info = ServiceConstants.association_info[@order_by&.to_sym]
    end

    def set_ci_change_source
      @item.from_services = true
    end

    def get_conditions
      if params[:ids].blank?
        conditions = super.first
        conditions = "#{conditions} AND cmdb_config_items.trashed = 0" if params[:trashed].to_s.to_bool
        return conditions
      end
      params[:ids] = params[:ids].split(',') unless params[:ids].is_a?(Array)
      params[:ids].reject! { |id| id.to_i > Cmdb::CmdbConstants::MAX_BIGINT_VAL }
      { display_id: params[:ids].map!(&:to_i) }
    end

    def self.wrap_params
      [:service, exclude: [], format: [:json, :multipart_form]]
    end

    def delink_integrations
      Ams::DelinkIntegrations.enqueue({ asset_id: @item.display_id })
    end

    def permitted_fields
      fields = super
      fields |= [:from_potential_services] if private_api?
      if ParamsHelper.hash_like?(params[cname][:name])
        fields.delete("name")
        fields |= [name: {}]
      end
      fields
    end

    wrap_parameters(*wrap_params)
  end
end
