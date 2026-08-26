class Search::HomeController < Search::SearchController

	before_action :set_native_mobile, only: :index

	protected

		def mobile_search_classes
			to_ret = []
      
      if(params[:search_class].to_s.eql?("ticket"))
        to_ret = [ Helpdesk::Ticket ]
      elsif (params[:search_class].to_s.eql?("solutions"))
        to_ret = [ Solution::Article ] if privilege?(:view_solutions)
      elsif (params[:search_class].to_s.eql?("customer"))
        to_ret = [ User ] if privilege?(:view_contacts)
      else
      	to_ret = [ Helpdesk::Ticket ]
				to_ret << Helpdesk::Note unless current_user.restricted? or is_native_mobile?
				to_ret << Solution::Article if privilege?(:view_solutions) 
				to_ret << User if privilege?(:view_contacts)
      end

      to_ret
		end

		def search_classes
			respond_to do |format|
				format.html do
					all_classes
				end
				format.nmobile do 
					mobile_search_classes
				end
				format.json do
					all_classes
				end
				format.xml do 
					all_classes
				end
			end
		end

		def initialize_search_parameters
			super
			if action_name == "suggest"
				@suggest = true
				@search_recursion_limit = 2
				@result_count_limit = 15
			end
		end
end
