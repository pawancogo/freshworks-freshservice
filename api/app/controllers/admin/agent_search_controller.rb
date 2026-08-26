# frozen_string_literal: true

module Admin
  class AgentSearchController < ApiApplicationController
    before_action :validate_filter_params, only: [:index]
    before_action :require_copilot_addon

    def index
      service = Admin::AgentSearchService.new(
        account: current_account,
        user: api_current_user,
        search_term: search_term
      )

      render_data(service.call, status: :ok)
    rescue => e
      Rails.logger.error "[AgentSearchController] Error in index: #{e.message}"
      render_empty_json
    end

    private

    def validate_filter_params
      params.permit(*ApiConstants::DEFAULT_INDEX_FIELDS, :term, :search_term)
    end

    def search_term
      @search_term ||= begin
        raw = (params[:term] || params[:search_term]).to_s.strip
        extracted = safe_extract_term(raw)

        max_len = Search::SearchHelper::MAX_SEARCH_TERM_LENGTH
        extracted[0...max_len]
      end
    end

    def safe_extract_term(term)
      Search::Utils.extract_term(term, false).to_s.strip
    rescue StandardError => e
      Rails.logger.warn "[AgentSearchController] Fallback to raw term: #{e.message}"
      term
    end

    def render_empty_json
      render json: { agents: [], total: 0 }, status: :ok
    end

    def require_copilot_addon
      return if current_account.freddy_copilot_addon?
      render_request_error(:require_feature, 403, feature: 'Freddy Copilot')
    end
  end
end
