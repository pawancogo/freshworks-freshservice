class SearchDrop < BaseDrop
  	include Rails.application.routes.url_helpers

	def initialize(source)
		super source
	end

	def term
		@source[:term]
	end

	def result_count
		@source[:search_results].size
	end

	def is_v2
		@source[:v2]
	end

	def results
		@source[:search_results]
	end

	def current_filter
		@source[:current_filter]
	end

	def pagination
		@source[:pagination]
	end

	def filters
		def_list = [
			[:solutions, support_search_solutions_path(term: term), @portal.has_solutions],
			[:tickets, support_search_tickets_path(term: term), @portal.has_user_signed_in],
			[:archived_tickets, support_search_archived_tickets_path(term: term), Account.current.ticket_archival? && @portal.has_user_signed_in],
			[:catalog_items, support_search_catalog_items_path(term: term), @portal.has_user_signed_in && Account.current.features_included?(:service_catalog)],
			[:changes, changes_support_search_path(term: term), @portal.has_user_signed_in && Account.current.portal_config?(:request_for_change) && @portal.user.user_allowed_req_groups?]
		].map{ |t| {name: t[0], url: t[1]} if(t[2]) }.compact

		(def_list.size > 1) ?
			def_list.unshift({  name: :all, 
		    			  		url: h(support_search_path(term: term)) }) : []
	end

end