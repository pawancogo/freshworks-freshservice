# frozen_string_literal: true

module StatusPage
  class ServicesController < Asset::ServicesController
    around_replica_for(actions: %i[index])

    def results_from_db
      scoper.preload(asset_preloads)
            .where(get_conditions)
            .joins(join_clause)
            .order(order_clause)
            .paginate(page: page, per_page: per_page)
    end

    private

    def feature_name
      %i(cmdb display_alert_management service_awareness status_page)
    end

    def engine_url_for
      status_page_engine.url_for(only_path: false)
    end

    def fetch_all_services
      query = "(#{Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS.map { |_key, val| "#{Asset::ServiceConstants::HEALTH_FIELD}: #{val}" }.join(' OR ')}) AND workspace_id: #{privileged_workspaces}"
      Asset::AssetSearchWithFilter.query_hash(query).results(search_and_filter_options)
    end

    def validate_filter_params
      @query_hash = super
      return @query_hash if @query_hash&.include?('workspace_id')

      @query_hash = [@query_hash, "workspace_id: #{privileged_workspaces}"].compact.join(' AND ')
    end

    def privileged_workspaces
      User.current.user_workspaces_for_privileges(privileges).pluck(:display_id).join(',')
    end
  end
end
