module Software::ApplicationSearch
	extend ActiveSupport::Concern

	def es_search(filter_params, search_term)
		results = nil
		exact_match = Search::Utils.exact_match?(search_term)
		context = exact_match ? "software_application_exact" : "software_application"
		es_params = {
			search_term: Search::Utils.extract_term(search_term, exact_match),
			account_id: Account.current.id,
			request_id: UUIDTools::UUID.timestamp_create.hexdigest,
			size: per_page,
			offset: per_page * (page.to_i - 1),
			from: per_page * (page.to_i - 1)
		}
		status_id = Cmdb::Application::STATUS_CODES.key(filter_params[:filter].to_sym) if filter_params[:filter].present?
		es_params.merge!(status_id: status_id) if status_id

		if User.current
			fql = Workspace::PermissibleQuery::CmdbApplicationsSearch.build(User.current).to_s
			es_params.merge!(freshquery: fql) if fql.present?
		end

		results = Search::V2::QueryHandler.new({
			account_id:   Account.current.id,
			context:      context,
			es_models:    { 'softwareapplication' => { model: 'Cmdb::Application', associations: [:application_category, :manufacturer] } },
			current_page: page,
			offset:       per_page * (page.to_i - 1),
			types:        ['softwareapplication'],
			es_params:    es_params
			}).query_results
		results.nil? ?  db_search(filter_params,search_term) : results #TODO - the fallback when search serive is down needs to be handled
	end

	def db_search(filter_params, search_term)
		scoper.where(["cmdb_applications.name like ?", "#{search_term}%"]).filter_records(params: filter_params, filter: 'Cmdb::Filters::ApplicationFilter' )
	end
end
