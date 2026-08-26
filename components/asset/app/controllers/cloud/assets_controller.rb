# frozen_string_literal: true
module Cloud
  class AssetsController < ::Asset::AssetsController
    include CloudConstants
    include AsyncApiJobsHelper
    include Asset::AssetBulkActionValidationConcern
    include Marketplace::ApiActions

    skip_before_action :load_object, only: [:bulk_destroy, :bulk_delete_forever, :bulk_restore, :empty_trash, :bulk_update, :render_catalog_item]
    before_action :validate_cloud_asset_type
    before_action :parse_order_params, only: [:index]
    before_action :validate_filter_params, :delegate_filter_validation, only: [:index]
    before_action :validate_bulk_action_params, only: [:bulk_destroy, :bulk_delete_forever, :bulk_restore, :bulk_update]
    before_action :validate_params, only: [:bulk_update]
    before_action :load_objects, :validate_invalid_ids, only: [:bulk_delete_forever, :bulk_restore]
    before_action :set_http_status, only: [:bulk_restore]
    before_action :load_catalog_items, only: [:render_catalog_item]

    def bulk_update
      request_id = request.uuid
      update_job_details_in_redis(Account.current.id, request_id, { 'status_id': ASYNC_API_JOB_STATUSES['QUEUED'], 'user_id': current_user.id})
      store_in_s3('request', request_id, { asset_ids: @input_ids, attributes: params[cname], current_user_id: current_user.id })
      SidekiqWorker.enqueue(Asset::AsyncAssetBulkUpdateWorker, { request_id: request_id, action: 'bulk_update_assets' })
      @response_data = async_api_response(request_id)
      render '/response', status: :accepted
    end

    def bulk_destroy
      request_id = request.uuid
      update_job_details_in_redis(Account.current.id, request_id, { 'status_id': ASYNC_API_JOB_STATUSES['QUEUED'], 'user_id': current_user.id})
      store_in_s3('request', request_id, { asset_ids: @input_ids, current_user_id: current_user.id })
      SidekiqWorker.enqueue(Asset::AssetBulkDeleteWorker, { request_id: request_id, action: 'bulk_delete_assets' })
      @response_data = async_api_response(request_id)
      render '/response', status: :accepted
    end

    def bulk_delete_forever
      unless @items.empty?
        ids = @items.map(&:id)
        ActiveRecord::Base.execute('update cmdb_config_items set trashed = 1 where id  in (?) and account_id=? and (deleted = 1 or disabled = 1)', ids, current_account.id)
        SidekiqWorker.enqueue(Asset::DestroyCmdbConfigItems, { asset_ids: ids })
      end
      head :no_content
    end

    def bulk_restore
      succeeded = []
      failed = []
      @items.each do |item|
        item.deleted = item.disabled = false
        if item.save
          @http_statuses[HTTP::Status::OK] ||= true
          succeeded << item
        else
          failed << construct_failed_item_hash(item)
        end
      end
      failed.concat(@invalid_id_errors)
      succeeded_data = Asset::ConfigItemBlueprint.render_as_hash succeeded, view: :private_api_show
      @response_data = { assets: {} }
      @response_data[:assets][:succeeded] = succeeded_data
      @response_data[:assets][:failed] = failed
      status = ((@http_statuses.size > 1) ? :multi_status : @http_statuses.first[0])
      render '/response', status: status
    end

    def render_catalog_item
      Rails.logger.info("message=fetching cloud catalog item, params=#{params}")
      response = build_catalog_item_response
      Rails.logger.info("message=rendering response, response=#{response}")
      render_view(Asset::ConfigItemBlueprint, response, 200, view: :cloud_catalog_item)
    end

    def empty_trash
      ActiveRecord::Base.connection.execute("update cmdb_config_items set trashed = 1 where account_id=#{current_account.id} AND roots_ref_id = #{Cmdb::CmdbConstants::CI_TYPES[:cloud]} AND (deleted = 1 OR disabled = 1)")
      SidekiqWorker.enqueue(Asset::DestroyCmdbConfigItems, {})
      head :no_content
    end

    private

    def controller_name
      'cloud_asset'
    end

    def parse_order_params
      @order = params[:order_type] || Asset::AssetConstants::DEFAULT_ORDER_TYPE
      @order_by = params[:order_by] || Asset::AssetConstants::DEFAULT_ORDER_BY.to_s
    end

    def scoper
      current_account.config_items.cloud_assets
    end

    def load_catalog_items
      @errors = []
      @config_item = scoper.active.permissible(current_user).find_by(id: params['config_item_id'])
      render_errors({ config_item_id: :invalid_assets }, { assets: params['config_item_id'] }) and return if @config_item.blank?
      return unless asset_type_supported?
      render_errors({ source_account_id: :missing_source_account_id }, { asset_name: @config_item.name }) and return unless check_asset_config
      @ci_type_label = @config_item.ci_type.label
      @cloud_catalog_item_names = Cloud::CloudConstants::CLOUD_CATALOG_ITEMS_MAP[@config_item.ci_type.ref_id].values
      @catalog_items = get_catalog_items
      render_errors({ catalog_items: :missing_catalog_items }) and return if @catalog_items.blank?
    end

    def check_asset_config
      cloud_apps_response = load_cloud_management_app(params['app_id'])
      return false if invalid_cloud_apps_response?(cloud_apps_response)
      cloud_apps_response[params['app_id']].body['installations'].to_s.include?(@config_item.get_source_account_id)
    end

    def invalid_cloud_apps_response?(cloud_apps_response)
      cloud_apps_response.blank? || cloud_apps_response[params['app_id']].blank? || cloud_apps_response[params['app_id']].body['installations'].blank?
    end

    def get_catalog_items
      current_user.account.catalog_items.joins('INNER JOIN catalog_categories ON catalog_categories.id = catalog_items.category_id').where('catalog_categories.name = ? and catalog_items.name in (?) and catalog_items.deleted = false', Cloud::CloudConstants::CLOUD_CATALOG_CATEGORY_NAME, @cloud_catalog_item_names)
    end

    def asset_type_supported? # Validate if take action is supported for given asset type
      render_errors({ asset_type_id: :take_action_not_supported }, { ci_type_id: @config_item.ci_type.label }) and return false unless CLOUD_CATALOG_ITEMS_MAP.key?(@config_item.ci_type.ref_id)
      CLOUD_CATALOG_ITEMS_MAP.key?(@config_item.ci_type.ref_id)
    end

    def build_catalog_item_response
      {
        ci_type_id: @config_item.ci_type_id,
        catalog_items: @catalog_items.map do |catalog_item|
          {
            action_name: Cloud::CloudConstants::CLOUD_CATALOG_ITEMS_MAP[@config_item.ci_type.ref_id].key(catalog_item.name.strip),
            catalog_display_id: catalog_item.display_id,
            catalog_item_id: catalog_item.id
          }
        end
      }
    end

    def load_objects
      if([:bulk_delete_forever, :bulk_restore].include?(@action))
        @invalid_ids = @input_ids.select(&:negative?) # marking negative ids as invalid.
        @input_ids = @input_ids - @invalid_ids
        @items = scoper.permissible(current_user).where(id: @input_ids)
      else
        @items = fetch_items
        load_type_fields_properties(@items) if @items.present? && sideload_options.include?('type_fields')
        add_link_header(page: (page + 1)) if @items.next_page.present?
        add_total_entries(@items.total_entries)
      end
    end

    def validate_invalid_ids
      @invalid_ids.concat(@input_ids - @items.map(&:id)) if @items.size < @input_ids.size
      @invalid_id_errors = @invalid_ids.present? ? @invalid_ids.map { |id| { id: id, http_code: ErrorConstants::API_HTTP_ERROR_STATUS_BY_CODE[:not_found], error: render_404_error(:ids, id) } } : []
    end

    def valid_asset_type?
      @ci_type = Cmdb::CiType.find_from_cache({ id: @ci_type_id}, true)
      render_errors({ asset_type_id: :invalid_ci_type}, {ci_type: @ci_type_id}) and return false if @ci_type.nil? || !@ci_type.is_cloud?
      render_errors({ asset_type_id: :disabled_ci_type}, {ci_type: @ci_type_id}) and return false if @ci_type.disabled?
      true
    end

    def set_http_status
      @http_statuses = {}
      @http_statuses[ErrorConstants::API_HTTP_ERROR_STATUS_BY_CODE[:not_found]] ||= true if @invalid_id_errors.present?
    end

    def load_type_fields_properties(results)
      ci_type_ids = Set.new(results.map(&:ci_type_id))
      @level_fields_mapping = Cmdb::CiType.level_fields_mapping(ci_type_ids)
    end

    def permissible_filter_params
      ApiConstants::DEFAULT_INDEX_FIELDS + CloudConstants::PERMITTED_FILTER_PARAMS
    end

    def validate_cloud_asset_type
      @cloud_ci_type = Cmdb::CiType.cloud
      render_errors({ asset_type_id: :disabled_cloud_asset_type }, { ci_type: @cloud_ci_type.id }) and return if @cloud_ci_type.disabled?
    end

    def validate_filter_params
      params.permit(permissible_filter_params)
      params[:query_hash] = JSON.parse(params[:query_hash]) if params[:query_hash].present?
      @asset_filter = Cloud::AssetsFilterValidation.create(params.merge(cname: 'cloud_asset'))
      render_errors(@asset_filter.errors, @asset_filter.error_options) unless @asset_filter.valid?
    end

    def validate_bulk_action_params
      params.except(:cloud_asset).permit(Cloud::AssetConstants::BULK_DELETE_FIELDS, ApiConstants::DEFAULT_PARAMS) unless @action == :bulk_update
      render_errors({ids: :missing_field}) and return if params[:ids].blank?
      @input_ids = params[:ids].split(',').map { |id| id.to_i }
      render_request_error(:max_asset, 400) and return if @input_ids.size > Cloud::AssetConstants::MAX_BULK_ITEMS
      params[cname].delete(:ids) if @action == :bulk_update
    end

    def delegate_filter_validation
      @delegate_validator = Cloud::AssetsDelegator.create(params.merge(cname: 'cloud_asset'))
      render_errors(@delegate_validator.errors, @delegate_validator.error_options) unless @delegate_validator.valid?
    end

    def render_404_error(field, item_id)
      render_bulk_api_errors(:invalid_id, field, nil, ErrorConstants::API_HTTP_ERROR_STATUS_BY_CODE[:not_found], BaseError.new(:invalid_id, id: item_id).message)
    end

    def render_bulk_api_errors(code, field, nested_field, http_code, message)
      { code: code, field: field, nested_field: nested_field, http_code: http_code, message: message }
    end

    def construct_failed_item_hash(failed_item)
      @http_statuses[ErrorConstants::DEFAULT_HTTP_CODE] ||= true
      failed_item_hash = { id: failed_item.id.to_s, errors: {}, http_code: ErrorConstants::DEFAULT_HTTP_CODE }
      failed_item.errors.messages.each do |error_field, error_reasons|
        failed_item_hash[:errors][error_field] = error_reasons.join(', ') # error_reasons may contain multiple validation failures for that field.
      end
      failed_item_hash
    end

    def construct_invalid_item_id_hash(invalid_item_id)
      @http_statuses[ErrorConstants::API_HTTP_ERROR_STATUS_BY_CODE[:not_found]] ||= true
      {
        id: invalid_item_id,
        errors: { id: :invalid_id },
        error_options: { id: { id: invalid_item_id.to_s, code: :not_found } } # not_found code renders with 404 status
      }
    end

    def blueprinter_options
      options = { root: :cloud_assets, view: :private_api_cloud_index, meta: ListMetaBuilder.new(@items) }
      show_type_fields? ? options.merge!(type_field_render_options) : options
    end

    def type_field_render_options
      {
        type_fields: show_type_fields?,
        level_fields_mapping: @level_fields_mapping
      }
    end

    def search?
      params[:search].present?
    end

    def get_search_params
      order_by = Asset::Filters::Constants::ES_SORTABLE_COLUMNS.include?(@order_by) ? @order_by : 'created_at'
      search_params = { sSearch: params[:search]&.strip, iSortCol_0: order_by, sSortDir_0: @order }
      search_params.merge!(search_trash: true) if params[:filter_name].eql?(STATIC_VIEWS_TO_DEFAULT_FILTER_NAME.key('trash'))
      search_params
    end

    def fetch_items
      return Cmdb::ConfigItem.search_ci(current_account, @cloud_ci_type, page, get_search_params, false, nil, per_page) if search?
      filter_params = {
          order_by: @order_by ,
          order_type: @order,
          asset_type_id: @delegate_validator.asset_type.id,
          query_hash: params[:query_hash],
          filter_name: params[:filter_name],
          page: page,
          per_page: per_page,
          preload: cloud_preloads
      }
      scoper.permissible(current_user).filter_records(params: filter_params, filter: 'Cmdb::Filters::CloudAssetFilter')
    end

    def cloud_preloads
      CLOUD_ASSOCIATIONS + asset_preloads
    end

    def self.wrap_params
      [:cloud_asset, exclude: [], format: [:json, :multipart_form]]
    end

    wrap_parameters(*wrap_params)
  end
end
