module Ticket::Search
  class TicketsGlobalSearchController < ApiSearch::SearchController
    include ::Ticket::TicketsHelperMethods

    def index
      begin
        results = Search::V2::QueryHandler.new({
              account_id:   current_account.id,
              context:      :tickets_global_search,
              es_models:    ApiSearchConstants::TICKET_ASSOCIATIONS,
              current_page: params[:page] ? params[:page].to_i : ApiSearchConstants::DEFAULT_PAGE,
              per_page:     params[:per_page] ? params[:per_page].to_i : ApiSearchConstants::MAX_ITEMS_PER_PAGE,
              types:        ['ticket'],
              es_params:    es_params
          }).query_results
          result_hash = results.map do |r|
            res = r.attributes
            res['label'] = subject_style(r, current_account.onhold_and_closed_statuses_from_cache)
            res['requester_name'] = r.requester.name if params[:include].eql?('requester')
            res['ref_id'] = r.id
            res['status_name'] = r.status_name
            res['human_display_id'] = r.human_display_id
            res
          end
          @json_response = result_hash.to_json
          render '/json_response'
      rescue Exception => e
        Rails.logger.error "Searchv2 exception - #{e.message} - #{e.backtrace.first}"
        NewRelic::Agent.notice_error(e)
      end
    end

    private

    def es_params
      per_page = params[:per_page] ? params[:per_page].to_i : ApiSearchConstants::MAX_ITEMS_PER_PAGE
      page = params[:page] ? params[:page].to_i : ApiSearchConstants::DEFAULT_PAGE
      freshquery = JSON.parse(params[:query])
      es_params = { search_term: JSON.parse(params[:search_term]),
        freshquery: freshquery,
        request_id: request.uuid,
        size: per_page,
        from: per_page * (page.to_i - 1)
       }
      fq = Workspace::PermissibleQuery::TicketsGlobalSearch.build(current_user).to_s
      es_params[:freshquery] = if freshquery.present? && fq.present?
        "#{freshquery} AND #{fq}"
      elsif freshquery.present?
        freshquery
      elsif fq.present?
        fq
      end
      es_params
    end
  end
end
