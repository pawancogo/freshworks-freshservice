# frozen_string_literal: true
module AuroraSearchService
  class Utils
    def self.construct_payload(es_params)
      {
        query: es_params[:search_term].to_s.truncate(255, omission: ''),
        page: es_params[:page].to_i,
        per_page: es_params[:size] || Search::Utils::MAX_PER_PAGE,
        params: {
          hybrid_alpha: 0.32
        },
        search_type: 'hybrid',
        freshquery: es_params[:freshquery]
      }.to_json
    end
  end
end
