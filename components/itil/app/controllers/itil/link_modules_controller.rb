class Itil::LinkModulesController < ApplicationController

  include Itil::Search::ProjectResultJson
  include Itil::Permissions
  include Itil::ItilControllerMethods

  around_replica_for(actions: %i[search_incident search_change search_solution search_problem search_release search_project])

  before_action :set_native_mobile, only: :search_incident
  before_action :set_load_assoc, only: [:search_change, :search_problem, :search_release]
  # before_action :verify_module, only: :search_project

  PROJECT_LINKABLE_MODULES = [ "ticket", "change"].freeze
  SOLUTIONS_GLOBAL_SEARCH = "solutions_global_search"

  def search_incident
    @load_assoc = { :include => :ticket_status }
    process_results search(Helpdesk::Ticket)
  end

  def search_change
    process_results search(Itil::Change)
  end

  def search_problem
    process_results search(Itil::Problem)
  end

  def search_release
    process_results search(Itil::Release)
  end

  def search_project
    items = []
    exact_match = SearchUtil.es_exact_match?(params[:search_string])
    params[:search_string] = Search::Utils.extract_term(params[:search_string], exact_match) if exact_match
    if !params[:search_string].blank?
      params[:check_ownership] = true if !current_user.privilege?(:manage_all_projects)
      params[:exact_match] = exact_match if exact_match
      @result_set = ServiceHelpers::ServiceHandler.make_adhoc_call(search_projects_path, "GET", {:account => current_account, 
        :user => current_user, :shard => request.env['SHARD'].shard_name}, params)
      items = project_v2_json(true)
    end
    if @result_set.blank? && params[:search_string].blank?  # fallback to DB
        items = ServiceHelpers::ServiceHandler.make_adhoc_call(send("list_projects_itil_#{params[:module_type]}_path", :id => params[:module_id].to_i), "GET", {:account => current_account, :user => current_user, :shard => request.env['SHARD'].shard_name}, {"check_ownership" => !current_user.privilege?(:manage_all_projects)})
        items.each {|item| item.symbolize_keys! } 
    end
    render :partial => "/itil/shared/list_project_modules", :locals => { :items => items, :multiple => false }
  end

  def search_solution
    begin
      params[:filter_string] = SOLUTIONS_GLOBAL_SEARCH
      @searched_articles = search_in_service(Solution::Article)
    rescue => e
      NewRelic::Agent.notice_error(e)
    end
    render :partial => 'itil/problems/resolution/searched_solutions'
  end

  def link_solution
    problem = permissible_problems.find_by(id: params[:problem_id])
    if problem
      problem.problem_articles.create(:article_id => params[:article_id])
      redirect_to problem
    else
      handle_responses(itil_problems_url)
    end
  end

  private
   
    def verify_module
      if !PROJECT_LINKABLE_MODULES.include?params[:module_type]
       render_404 and return false
      end
    end


    def search(search_in = nil)
      return fetch_all_items search_in if params[:search_string].blank?
      search_in_service(search_in)
    end

    def search_in_service(search_in)
      exact_match = SearchUtil.es_exact_match?(params[:search_string])
      filter_params = params[:filter_string].split('|')
      account_id = current_account.id
      per_page = 25
      page = 1
      es_params = {
        search_term: params[:search_string],
        account_id: account_id,
        request_id: UUIDTools::UUID.timestamp_create.hexdigest,
        size: per_page,
        offset: per_page * (page.to_i - 1),
        from: per_page * (page.to_i - 1)
      }
      es_params.merge!(add_scope_params(filter_params[0]))
      es_params.merge!(get_params(filter_params, search_in))
      get_article_type_freshquery(es_params, params[:article_type]) if params[:article_type]
      Search::V2::QueryHandler.new({
        account_id:   account_id,
        context:      filter_params[0],
        exact_match:  exact_match,
        es_models:    esv2_model_assoc,
        current_page: page,
        offset:       per_page * (page.to_i - 1),
        types:        ["#{search_in.to_s.demodulize.downcase}"],
        es_params:    es_params
      }).query_results
    end

    def add_scope_params(type)
      params = {}
      mod = type.split('_')[0].singularize
      @user_groups = current_user.agent_groups.pluck(:group_id)
      if mod == 'incident'
        get_incident_freshquery(params)
      else
        params.merge!(get_itil_es_param_for_mod(mod))
      end
      params.merge!(solution_article_es_params) if type == SOLUTIONS_GLOBAL_SEARCH
      params
    end

    def get_incident_freshquery(params)
      fq = Workspace::PermissibleQuery::TicketsGlobalSearch.build(current_user).to_s
      params[:freshquery] = fq if fq.present?
    end

    def get_incident_freshquery_non_esm(params)
      if current_user.agent&.group_tickets_permission
        group_query = Search::Utils.build_freshquery({ "group_id": current_user.privileged_groups(:manage_tickets) })
        assigned_query = Search::Utils.build_freshquery({"group_id": [0], "responder_id": current_user.id}, 'AND' )
        params[:freshquery] = group_query + ' OR (' + assigned_query + ')'
      elsif current_user.agent&.assigned_tickets_permission
        group_query = Search::Utils.build_freshquery({ "group_id": current_user.agent_groups.pluck(:group_id).insert(0, 0) })
        assigned_query = Search::Utils.build_freshquery({ "responder_id": current_user.id} )
        params[:freshquery] = assigned_query + ' AND (' + group_query + ')'
      elsif current_account.secret_groups_enabled?
        params[:freshquery] = Search::Utils.build_freshquery({"group_id": (current_account.groups_from_cache.map(&:id) - current_user.unaccessible_group_ids_to_user).insert(0, 0)})
      end
    end

    def get_article_type_freshquery(es_params, article_type)
      article_type_query = Search::Utils.build_freshquery({"art_type": article_type})
      es_params[:freshquery] = es_params[:freshquery].present? ? "#{es_params[:freshquery]} AND #{article_type_query}" : "#{article_type_query}"
    end

    def get_params(filter_params, search_in)
      params = {}
      # model specific filters
      if search_in == Helpdesk::Ticket
        params[:ticket_ticket_type_ids] = [TicketConstants::ESM_TICKET_TYPES_BY_NAME['Incident']] unless filter_params[2].eql?("change")
      end
      case filter_params[0]
      when "incidents_for_problem" then
        params['itil_ticket_problem_id'] = 0
      when "incidents_for_change" then
        # filter_params[2] contains the target change type association column
        # filter_params[3] contains the other change type association column
        unless "asset".eql?(filter_params[1])
          params['itil_ticket_' + filter_params[2] + '_id'] = 0
          params['itil_ticket_' + filter_params[3] + '_id'] = filter_params[1].to_i
        end
      when "incidents_for_project" then
        params[:ticket_ticket_type_ids] = [TicketConstants::ESM_TICKET_TYPES_BY_NAME['Incident']]
      when "changes_for_incidents" then
        # filter_params[1] contains the display id of the change in other association type
        params[:display_id] = filter_params[1].to_i unless filter_params[1].blank?
      when "changes_for_project" then
        params[:project_id] = 0
      end
      params
    end

    def process_results results
      respond_to do |format|
        format.js {
          render :partial => "/itil/shared/list_modules", :locals => { :items => results, :multiple => params[:multiple] }
        }
        format.nmobile {
          render json: {results: results.map(&:to_mob_json_index)}
        }
      end
    end

    def get_all(search_in)
      load_obj = search_in == Helpdesk::Ticket ? :ticket_status : :itil_module_status
      search_in.latest.includes(load_obj).where("account_id=?", current_account.id)
    end

    def fetch_all_items search_in
      filter_params = params[:filter_string].split('|')
      search_in = search_in.permissible(current_user) if CommonConstants::SCOPE_MODULES.include?(search_in.to_s.demodulize.downcase.to_sym)
      case filter_params[0]
      when "incidents_for_problem" then
        search_in.visible.incidents_for_problem.includes(:ticket_status).where("helpdesk_tickets.account_id=?", current_account.id)
      when "incidents_for_change" then
        if "asset".eql?(filter_params[1])
          search_in.visible.includes(:ticket_status).where("helpdesk_tickets.account_id=?", current_account.id).order(updated_at: :desc).limit(25)
        else
          change_id = filter_params[1].to_i
          change_type = filter_params[2]
          other_change_type = filter_params[3]
          search_in.visible.incidents_for_change(change_id, change_type, other_change_type).includes(:ticket_status)
              .where("helpdesk_tickets.account_id=?", current_account.id)
        end
      when "incidents_for_project" then
        search_in.visible.incidents_for_project.includes(:ticket_status).where("helpdesk_tickets.account_id=?", current_account.id)
      when "changes_for_incident" then
        change_display_id = filter_params[1].to_i
        search_in.visible.changes_for_incident(change_display_id, current_account.id).includes(:itil_module_status)
            .where("itil_changes.account_id=?", current_account.id)
      when "problems_for_incident", "changes_for_incidents", "releases_for_changes", "changes_for_problems" then # case for no scope to be applied
        get_all(search_in)
      when "problems_for_change", "changes_for_release", "changes_for_project"
        load_obj = search_in.first.class == Helpdesk::Ticket ? :ticket_status : :itil_module_status
        search_in.visible.send(filter_params[0]).includes(load_obj).where("account_id=?", current_account.id)
      end
    end

    def esv2_model_assoc
      {
        'ticket'        => { model: 'Helpdesk::Ticket',   associations: [ :ticket_status ] },
        'problem'       => { model: 'Itil::Problem', associations: [ :itil_module_status ] },
        'change'        => { model: 'Itil::Change', associations: [ :itil_module_status ] },
        'release'       => { model: 'Itil::Release', associations: [ :itil_module_status ] },
        'article'       => { model: 'Solution::Article' }
      }
    end

    def set_load_assoc
      @load_assoc = { :include => :itil_module_status }
    end
end
