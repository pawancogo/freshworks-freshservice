# frozen_string_literal: true
module Ams
  class ServicesController < Asset::ServicesController
    include Ams::RenderConcern
    around_replica_for(actions: %i[index])

    def results_from_db
      scoper.preload(asset_preloads)
            .where(get_conditions)
            .joins(join_clause)
            .order(order_clause)
            .paginate(page: page, per_page: per_page)
    end

    # GET /alert-management/services/:service_id/alerts
    def alerts
      @response = ProxyService.new(alerts_filter_params, "#{Ams::Constants::CHANNEL_ENDPOINTS[:alerts]}", :GET).perform
      render_response(@response.body)
    end

    # GET /alert-management/services/:service_id/integrations
    def integrations
      @response = ProxyService.new(params, "#{Ams::Constants::CHANNEL_ENDPOINTS[:integrations]}?asset_id=#{params[:id]}", :GET).perform
      render_response(@response.body)
    end

    private

    def alerts_filter_params
      if asset_id_index.present?
        filter_params[asset_id_index]['value'] = [params[:id]]
      else
        filter_params << asset_id_filter
      end

      params[:filter] = filter_params.to_json
      params
    end

    def asset_id_filter
      { 'value' => [params[:id]], 'condition' => 'asset_id', 'operator' => 'is_in' }
    end

    def asset_id_index
      @asset_id_index ||= filter_params.find_index { |filter| filter['condition'] == 'asset_id' }
    end

    def filter_params
      @filter_params ||= JSON.parse(CGI.unescape(params[:filter] || '[]'))
    end

    def engine_url_for
      ams_engine.url_for(only_path: false)
    end
  end
end
