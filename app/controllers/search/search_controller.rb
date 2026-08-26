require 'json'

class Search::SearchController < ApplicationController

	include Search::SearchResultJson
	
	before_action :set_search_sort_cookie, only: :index

	before_action :initialize_search_parameters

	def index
		set_result_json
		post_process
	end

	protected

		def post_process
			respond_to do |format|
				default_responses format
			end
		end

		def default_responses format
			format.html do 
				if request.xhr? and !pjax_request?
					render :partial => '/search/result'
				else
					render 'search/index'
				end
			end
			format.js do 
				render :partial => 'search/search_sort'
			end
			format.json do
				render :json => @result_json
			end
      format.nmobile do
        array = []
        @result_set.each do |item|
          array << item.to_mob_json_search
        end
        render :json => array
      end
			unless "solutions".eql?(controller_name)
				format.xml do
					render_404
				end
			end
		end

		def all_classes
			classes = [ Helpdesk::Ticket ]
			classes << Helpdesk::Note unless current_user.restricted? or is_native_mobile?
			classes << Solution::Article if privilege?(:view_solutions) 
			classes << User if privilege?(:view_contacts)
			classes << Catalog::RequestedItem if !is_native_mobile? and current_account.features_included?(:service_catalog)
      classes << Itil::Problem if privilege?(:view_problems)
      classes << Itil::Change if privilege?(:view_changes)
      classes << Itil::Release if privilege?(:view_releases)
      classes << Itil::Note
      classes << Cmdb::ConfigItem if current_account.features_included?(:cmdb) && privilege?(:view_ci)
      classes << Cmdb::Contract if privilege?(:view_contracts)
      classes << Project if current_account.features_included?(:project) && privilege?(:view_projects) 
			classes
		end

		def initialize_search_parameters
			@search_key = params[:term] || params[:search_key] || ''
			initialize_search_sort
			@result_json = { :results => [], :current_page => 1 }
			@search_recursion_limit = 4
			@search_recursion_counter = 0
			@result_count_limit = 30
			@results = {}
			@searched_ticket_ids = []
			@keyword_search = respond_to?(:keyword_search_filters) and respond_to?(:keyword_search_queries) # Can be removed if its implemented for all
		end

		def initialize_search_sort
			@search_sort = params[:search_sort] || (cookies[:search_sort] || 
												(controller_name == "tickets" ? 'created_at' : @search_sort))
		end

		def set_search_sort_cookie
			cookies[:search_sort] = params[:search_sort] if params[:search_sort]
		end

		def set_result_json
			@result_json = @result_json.to_json
		end
end