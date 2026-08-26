class Search::AutocompleteController < ApplicationController
  include ReadsToSlave
  include Search::AutocompleteFallbackMethods
  USER_ASSOCIATIONS = { User => { :include => [ :account, :user_emails] }}
  MOBILE_USER_ASSOCIATIONS = { User => { :include => [ :account, :user_emails, :avatar] } }
  skip_before_action :check_privilege, only: :all_users
  before_action :check_anonymous_user, only: :all_users

  def all_users
    params[:q].gsub!(/\..*/, '')
      if params[:user_id].blank? #added for reporting manager to exclude self user
        requesters = { :results => results.map{|x| x.search_data(is_native_mobile?)}.flatten} 
      else
        requesters = { :results => user_excluded_results.map{|x| x.search_data(is_native_mobile?)}.flatten} 
      end
  ensure
    respond_with_kbase requesters
  end

  def tags
    tags = { results: tag_results.map { |tag| { value: tag.name } } }
    respond_to do |format|
      format.json { render :json => tags.to_json }
    end
  end

  def itil_requesters
    params[:q].gsub!(/\..*/, '')
      if params[:user_id].blank? #added for reporting manager to exclude self user
        requesters = { :results => results.map{|x| x.user_basic_info}.flatten} 
      else
        requesters = { :results => user_excluded_results.map{|x| x.user_basic_info}.flatten} 
      end
  ensure
      respond_with_kbase requesters
  end

  def project_users
    users = agent_priv_sql
  ensure
    respond_with_kbase users
  end

  def itil_agents
    agents = itil_agents_sql
  ensure
    respond_to do |format|
      format.json { render json: agents.to_json }
    end
  end
end