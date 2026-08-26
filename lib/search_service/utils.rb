module SearchService
  class Utils
    DEFAULT_LOCALE    = 'default'

    def self.construct_payload(types, template_name, es_params, locale = DEFAULT_LOCALE)
      per_page = es_params[:size].to_i <= 0 ? Search::Utils::MAX_PER_PAGE : es_params[:size].to_i
      if template_name.start_with?('fullTextSearch_')
        unless Account.current.itsm_task_search? && template_name.eql?('fullTextSearch_task')
          es_params[:freshquery] = es_params[:freshquery].present? ? "~@all:'#{es_params[:search_term]}' and #{es_params[:freshquery]}" : "~@all:'#{es_params[:search_term]}'"
        end
        template_name = 'fullTextSearch'
      end
      payload = {
        search_term: es_params[:search_term].to_s.truncate(255, omission: ''),
        documents: types,
        context: template_name,
        params: es_params.except(:search_term, :account_id, :size, :from, :sort_by, :sort_direction, :freshquery),
        per_page: per_page,
        page: es_params.key?(:page) ? es_params[:page].to_i : (es_params[:from].to_i / per_page) + 1 ,
        sort_by: es_params[:sort_by],
        sort_direction:  es_params[:sort_direction],
        freshquery: es_params[:freshquery] # to handle filter along with search
      }
      payload.to_json
    end

    def self.construct_list_payload(es_params)
      per_page = (es_params[:size].to_i <= 0) ? Search::Utils::MAX_PER_PAGE : es_params[:size].to_i
      payload = {
        per_page: per_page,
        page: es_params.key?(:page) ? es_params[:page].to_i : (es_params[:from].to_i / per_page) + 1 ,
        freshquery: es_params[:freshquery],
        sort: {
          "#{es_params[:sort_by]}": "#{es_params[:sort_direction]}"
        }
      }
      payload.to_json
    end
  end
end
