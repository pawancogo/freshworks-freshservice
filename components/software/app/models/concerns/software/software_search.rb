module Software::SoftwareSearch
  extend ActiveSupport::Concern

  def directory_es_search(search_term)
    context = 'saas_product'
    es_params = {
          search_term: search_term,
          account_id: 0,
          request_id: UUIDTools::UUID.timestamp_create.hexdigest,
          size: per_page,
          offset: per_page * (page.to_i - 1),
          from: per_page * (page.to_i - 1)
        }
    begin
      results = Search::V2::QueryHandler.new({
            account_id:   0,
            context:      context,
            es_models:    { 'saasproduct' => { model: 'Directory::Software' } },
            current_page: page,
            offset:       per_page * (page.to_i - 1),
            types:        ['saasproduct'],
            es_params:    es_params,
            fallback:     true,
            global_table: true
          }).query_results
    rescue
      results = db_search(es_params[:search_term])
    end
    results
  end

  def db_search(search_term)
    scoper.where(['name like ?', "%#{search_term}%"])
  end
end
