# frozen_string_literal: true

module FederatedSearch
  module Datasource
    class SyncDetails
      DEFAULT_PAGE_SIZE = 300
      DEFAULT_PAGE = 1
      def initialize(params)
        @params = params
        @page = params[:page] || DEFAULT_PAGE
        @per_page = (params[:per_page].presence || DEFAULT_PAGE_SIZE).to_i
      end

      def call
        http_call.body.with_indifferent_access
      end

      def http_call
        VirtualAgent::FreshconnectProxy.new(
          request_method: :get,
          url: url,
          headers: FederatedSearch::HEADERS,
          handler_type: :search,
          params: query_params
        ).call
      end

      def url
        "#{ES_V2_CONFIG[:esv2_service_host]}/v1/federated/#{ES_V2_CONFIG[:product_name]}/#{Account.current.id}/datasources/#{@params[:datasource_id]}/syncs/#{@params[:sync_id]}/details"
      end

      def query_params
        {
          page: @page,
          per_page: @per_page,
          action: @params[:action],
          status: @params[:status]
        }.compact
      end
    end
  end
end
