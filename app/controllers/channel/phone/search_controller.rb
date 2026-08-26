class Channel::Phone::SearchController < Search::V2::SpotlightController

	include ::Phone::AuthConcern

	  skip_before_action :check_account_restriction

	  #spotlight specific filters
	  skip_before_action :save_search_filters
	  skip_before_action :get_search_filters
	  skip_before_action :set_search_sort_cookie

	  #{:term => "+919436287436", :country_code => "+91"}
	  #No user privilege check- to handle request without agent_email - for Twilio-Freshcaller-Freshservice call
	  def requesters 
	    (handle_rendering && return) if @es_search_term.blank?
	    @search_context = :user_lookup_search
	    @klasses = ['User']
	    @es_search_term = params[:term].sub('+', '')#with country_code, excluding "+" in phone number
	    unless search(esv2_agent_models) { |res| break if res.blank? && params[:country_code].present? }
	      @es_search_term = params[:term].sub(params[:country_code],'')#without country_code
	      search(esv2_agent_models)
	    end
      end

	  def user_json user
	  	ret_hash = super
	  	ret_hash[:mobile] = (user.mobile unless user.mobile.blank?)
		ret_hash
	  end

end