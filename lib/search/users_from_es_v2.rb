# frozen_string_literal: true

class Search::UsersFromEsV2
  def initialize(additional_query_params: {}, search_term:, department:, per_page: ApiSearchConstants::MAX_ITEMS_PER_PAGE, freshquery_params: 'deleted:false', search_context: :requester_autocomplete)
    @search_term = search_term
    @department = department
    @per_page = per_page
    @freshquery_params = freshquery_params
    @search_context = search_context
    @additional_query_params = additional_query_params
  end

  def call
    Search::V2::QueryHandler.new({
        account_id:   Account.current.id,
        context:      @search_context,
        exact_match:  :true,
        types:        ['user'],
        es_models:    { 'user' => { model: 'User' } },
        es_params:    ({
          account_id:  Account.current.id,
          search_term:  @search_term,
          size: @per_page,
          freshquery: freshquery_modified_params
        }).merge(department_params),
        fallback: true
    }).query_results
  rescue StandardError => error
    Rails.logger.error("Error while getting search users result: #{error.message}")
    users_from_db
  end

  private

  def freshquery_modified_params
    @freshquery_params.concat(" and belongs_to_workspace_ids:#{@additional_query_params[:belongs_to_workspace_ids]}") if @additional_query_params[:belongs_to_workspace_ids].present?
    @freshquery_params.concat(" and workspace_ids:#{@additional_query_params[:workspace_id]}") if @additional_query_params[:workspace_id].present?
    @freshquery_params.concat(" and agent_group_ids:#{@additional_query_params[:group_id]}") if @additional_query_params[:group_id].present?
    @freshquery_params
  end

  def department_params
    return {} unless @department
    {department_names: User.current.department_names.join('","') }
  end

  def users_from_db
    all_users = Account.current.users.where('users.email like ?', "%#{@search_term}%").select('name, email, users.id')
    all_users = all_users.joins(:workspace_users).where('workspace_users.workspace_id in (?)', @additional_query_params[:belongs_to_workspace_ids]) if @additional_query_params[:belongs_to_workspace_ids].present?
    all_users = all_users.joins(:department_users).where('itil_department_users.department_id in (?)', User.current.department_ids) if @department.present?
    all_users.limit(@per_page)
  end
end
