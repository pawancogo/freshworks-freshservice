module Itil::Permissions

	def verify_itil_permission(item, mod)
      unless item && current_user && current_user.safe_send("has_#{mod}_permission?",item)
       mod.downcase.eql?('ticket') ? handle_responses(helpdesk_tickets_url) : handle_responses(send("itil_#{mod}s_url"))
      end
  end
  
  def verify_assoc_permission
    item_ids = params[:multiple].to_bool ? params[:itil_item] : [].push(params[:itil_item_id])
    item_count = send("permissible_#{params[:mod]}s").where(:id => item_ids).count
    handle_responses(item_url) if (item_count != item_ids.length)
  end

  def verify_dissoc_permission
    permissible_item_count = send("permissible_#{params[:type]}s").where(:id => params[:module_id]).count
    handle_responses(item_url) if (permissible_item_count == 0)
  end

  def access_denied_message
    t("flash.general.access_denied") 
  end

  def handle_responses(redirect_url = send(Helpdesk::ACCESS_DENIED_ROUTE), anchor = "", error_msg = nil)
    flash[:error] = (error_msg || access_denied_message)

    respond_to do |format|
      format.html {
        if request.xhr?
          render body: "<script>window.location.href='#{redirect_url}'</script>"
        else 
          redirect_to redirect_url unless request.headers['X-PJAX']
          render body: "abort" if request.headers['X-PJAX']
        end
      }
      format.json {
        render :json => current_user ? {:access_denied => true} : {:require_login => true}}
      format.js {
        render :js => "window.location.href='#{redirect_url}'"
        return
      }
      format.nmobile do
        render json: {access_denied: true}, status: :forbidden
      end
    end
  end

  def get_itil_es_params
    mod = @search_context.to_s.split('_')[0].singularize.to_sym
    CommonConstants::ITIL_MODULES.include?(mod) ? get_itil_es_param_for_mod(mod) : {}
  end

  def get_itil_es_param_for_mod(mod)
    es_params = {}
    priv = CommonConstants::VIEW_PRIVILEGE_MAPPING[mod.to_sym]
    fq = Workspace::PermissibleQuery::PcrGlobalSearch.build(current_user, mod, priv).to_s
    es_params[:freshquery] = fq if fq.present?
    es_params
  end

  def es_ticket_permissions
    es_params = {}
    fq = Workspace::PermissibleQuery::TicketsGlobalSearch.build(current_user).to_s
    es_params[:freshquery] = fq if fq.present?
    es_params
  end

  def merge_solution_article_es_params(language_filter = true)
    es_params = {}
    es_params[:article_categories] = [params[:category_id].to_i] if params[:category_id].present?

    workspace_query = WorkspaceStrategies::Helpers::Freshquery::Solution.fetch(:ws_query, es_params, params[:workspace_id])
    append_freshquery(es_params, workspace_query) if workspace_query.present?

    unless current_user.can_view_all_solutions?
      restricted_user_params = get_restricted_user_params
      es_params.merge!(restricted_user_params) if restricted_user_params.present?

      visibility_query = ::Solutions::SolutionArticleVisibilityQuery.new(current_user, :privileged_groups).build
      append_freshquery(es_params, visibility_query) if visibility_query.present?
    end

    if apply_language(language_filter)
      language_query = ::Solution::Language.freshquery(params[:language])
      append_freshquery(es_params, language_query)
    end

    # Handle soft delete filter: only return deleted articles when filter=trash,
    # otherwise exclude deleted articles to match default_scope behavior
    if current_account.er_solution_soft_delete?
      es_params[:filter] = params[:filter] if params[:filter] == 'trash'
      deleted_value = (params[:filter] == 'trash') ? 'true' : 'false'
      deleted_query = Search::Fql.create_from_query("deleted:#{deleted_value}")
      append_freshquery(es_params, deleted_query.to_s)
    end

    es_params
  end
  alias_method :solution_article_es_params, :merge_solution_article_es_params

  private

  def get_restricted_user_params
    group_ids = current_user.privileged_groups(:view_solutions)
    return nil if group_ids.blank?

    {
      restricted_user: true,
      article_folder_group_ids: group_ids.first(256)
    }
  end

  def append_freshquery(es_params, query)
    return if query.blank?
    existing_query = es_params[:freshquery]
    es_params[:freshquery] = existing_query.present? ? "#{existing_query} AND #{query}" : query
  end

  def get_change_es_query(current_user)
    dept_ids = current_user.departments.map(&:id) if current_user.privilege?(:department_head)
    query_val = "(requester_id:#{current_user.id}"
    dept_ids = get_transformed_dept_sub_query(dept_ids)
    query_val << dept_ids
    query_val << ")"
    query_val << " AND deleted:false"
    query_val
  end

  def get_transformed_dept_sub_query(dept_ids)
    dep_sub_query = ""
    clause_query = " OR department_id:"
    dept_ids.each { |dep_id| dep_sub_query << clause_query << dep_id.to_s }
    dep_sub_query
  end

  private

  # In agent portal, when kbase_multilingual is disabled, language:null will be added
  # In agent portal, when kbase_multilingual is enabled, all articles will render except in the cases where language dropdown is available
  def apply_language(language_filter)
    (language_filter && !Account.current.kbase_multilingual_enabled?) || params[:language]
  end
end
