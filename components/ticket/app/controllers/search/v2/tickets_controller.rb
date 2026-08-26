# Ticket Specific searches
#
class Search::V2::TicketsController < ApplicationController
  
  include Search::SearchResultJson
  include Search::V2::AbstractController
  before_action :parse_workspace_ids, if: -> { params[:workspace_ids].present? }

  def index
    search_users if (@search_field == 'requester')

    @search_context = case @search_field
      when 'display_id'
        :merge_display_id
      when 'subject'
        :merge_subject
      when 'requester'
        :merge_requester
    end
    # If @search_context is not set, then return empty results
    return process_results unless @search_context
    search(esv2_agent_models)
  end
  
  private
  
    def construct_es_params
      super.tap do |es_params|
        es_params[:ticket_requester_ids] = @requester_ids if @search_field == 'requester'
        fq = Workspace::PermissibleQuery::TicketsGlobalSearch.build(current_user, workspace_ids: params[:workspace_ids]).to_s
        es_params[:freshquery] = fq if fq.present?
        
        es_params[:size]            = @size
        es_params[:sort_by]         = @search_sort
        es_params[:sort_direction]  = @sort_direction
      end
    end

    def process_results
      @result_set.each do |result|
        @result_json[:results] << send(%{helpdesk_ticket_json}, result) if result
      end
      super
    end
    
    def handle_rendering
      respond_to do |format|
        format.json { render :json => @result_json.to_json }
      end
    end
    
    # Workaround for fetching users from ES
    # Seperate as no need to load from DB
    #
    def search_users
      begin
        user_params = Hash.new.tap do |es_params|
         es_params[:account_id]      = current_account.id
         es_params[:search_term]     = @es_search_term
         es_params[:request_id]      = request.uuid
        end

        records = Search::V2::QueryHandler.new({
          account_id:   current_account.id,
          context:      :requester_autocomplete,
          exact_match:  @exact_match,
          types:        ['user'],
          es_models:    { 'user' => { model: 'User', associations: [] } },
          es_params:    user_params
        }).query_results
        @requester_ids  = records.map(&:id)
      rescue Exception => e
        Rails.logger.error "Searchv2 exception - #{e.message} - #{e.backtrace.first}"
        NewRelic::Agent.notice_error(e)
        @requester_ids  = []
      end
    end
  
    def initialize_search_parameters
      super
      @klasses            = ['Helpdesk::Ticket']
      @result_json        = { :results => [], :current_page => @current_page }
      @search_field       = params[:search_field]
      @search_by_field    = true #=> Used in search_result_json.
      
      if (@search_field == 'display_id')
        @search_sort      = 'display_id'
        @sort_direction   = 'asc'
      else
        @search_sort      = 'created_at'
        @sort_direction   = 'desc'
      end
    end
  
    # ESType - [model, associations] mapping
    # Needed for loading records from DB
    #
    def esv2_agent_models
      ticket_associations = [:requester]
      ticket_associations << :schema_less_ticket if (@search_field == 'requester')
      { 'ticket' => { model: 'Helpdesk::Ticket', associations: ticket_associations } }
    end

  def parse_workspace_ids
    params[:workspace_ids] = params[:workspace_ids].split(',').map!(&:to_i) unless params[:workspace_ids].is_a?(Array)
  end
end