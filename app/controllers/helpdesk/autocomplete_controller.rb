class Helpdesk::AutocompleteController < ApplicationController
	
	def requester
		requesters = { :results => results.map{|x| x.search_data}.flatten} 
		requesters[:results].push({ 
                  :id => current_account.kbase_email, 
                  :value => ""
                }) if params[:q] =~ /(kb[ase]?.*)/

		respond_to do |format|
			format.json { render :json => requesters.to_json }
		end
	end

  protected

  	def results
      @results ||= begin 
        return [] if params[:q].blank? 
        if params[:action] == "requester"
          scoper.matching_users_from(params[:q])
        end
      end
  	end
  	
  	def scoper
      requester_scope
  	end


  	def requester_scope
  		current_account.users
  	end


  	def requester_conditions
  		["name like ? or email like ? or phone like ?","%#{params[:q]}%","%#{params[:q]}%","%#{params[:q]}%"]
  	end

end