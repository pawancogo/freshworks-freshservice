# frozen_string_literal: true
# This service class will be moved to ams component in subsequent PRs
module Search
  module V2
    class GlobalAlertSearchHandler
      include Ams::Constants
      include Search::V2::GlobalSearchHelper

      def initialize(args = {})
        @account_id       = args[:account_id]
        @exact_match      = args[:exact_match]
        @types            = args[:types]
        @current_page     = args[:current_page]
        @offset           = args[:offset]
        @es_params        = args[:es_params]
      end

      def query
        begin
          params = construct_payload(@es_params)
          @response = Ams::ProxyService.new(params, ENDPOINTS[:alert_global_search], :GET, { accessible_workspace_ids: user_privileged_workspaces }).perform
          if @response.code == 200
            JSON.parse(@response.body)
          else
            Rails.logger.error "Ams failed with response #{@response.code} #{@response.body}"
            {}
          end
        rescue Circuitbox::OpenCircuitError, Circuitbox::ServiceFailureError, RestClient::NotFound => e
          Rails.logger.error "Ams exception - #{e.message} - #{e.backtrace}"
          NewRelic::Agent.notice_error(e)
          {}
        end
      end

      private

      def construct_payload(es_params)
        per_page = (es_params[:size].to_i <= 0) ? Search::Utils::MAX_PER_PAGE : es_params[:size].to_i
        {
          term: es_params[:search_term].to_s.truncate(255, omission: ''),
          per_page: per_page,
          page: es_params.key?(:page) ? es_params[:page].to_i : (es_params[:from].to_i / per_page) + 1
        }.tap do |hsh|
          hsh[:filter] = es_params[:filter] if es_params[:filter].present?
          hsh[:order_by] = es_params[:order_by] if es_params[:order_by].present?
          hsh[:order_type] = es_params[:order_type] if es_params[:order_type].present?
        end
      end
    end
  end
end
