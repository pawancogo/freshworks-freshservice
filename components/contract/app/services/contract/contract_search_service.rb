# frozen_string_literal: true
module Contract
  class ContractSearchService < ApplicationService
    attr_accessor :search_string, :uuid, :per_page, :page
    def initialize(search_term, uuid = nil, per_page = nil, page = nil)
      self.search_string = search_term
      self.uuid = uuid || UUIDTools::UUID.timestamp_create.hexdigest
      self.per_page = per_page || ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page]
      self.page = page || ApiConstants::DEFAULT_PAGINATE_OPTIONS[:page]
    end

    def call
      search
    end

    def search
      results = Search::V2::QueryHandler.new({
        account_id:   current_account.id,
        context:      'full_text_search',
        exact_match:  SearchUtil.es_exact_match?(search_string),
        es_models:    { 'contract' => { model: 'Cmdb::Contract' } },
        current_page: page,
        offset:       per_page * (page.to_i - 1),
        types:        ['contract'],
        es_params:    get_es_params
      }).query_results
      results
    end

    def get_es_params
      exact_match = SearchUtil.es_exact_match?(search_string)
      search_term = exact_match ? SearchUtil.es_filter_exact(search_string) : search_string
      return {
        search_term: search_term,
        account_id: current_account.id,
        request_id: uuid,
        size: per_page,
        offset: per_page * (page.to_i - 1),
        sort_by: 'created_at',
        sort_direction: 'asc',
        from: per_page * (page.to_i - 1),
        freshquery: "~name:'#{search_term}' OR ~contract_id:'#{search_term}'"
      }
    end
  end
end
