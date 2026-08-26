# frozen_string_literal: true
class Search::AssumedUserFreshQuery
  SEARCH_VALUES_LIMIT = 256
  def initialize
    @account = Account.current
    @user = User.current
  end

  def call
    user_department_head? ? assumed_dept_head_freshquery : assumed_freshquery
  end

  private

  def user_department_head?
    return @_user_department_head if defined?(@_user_department_head)
    @_user_department_head = @user && @account.secret_groups_enabled? && @user.privilege?(:department_head) && @user.departments.present?
  end

  def assumed_dept_head_freshquery
    requester_query + " OR ((" + @user.department_query + ") AND (" + assumed_freshquery + "))"
  end

  def assumed_freshquery
    group_query('-group_id', assumed_exclude_group_ids)
  end

  def requester_query
    Search::Fql.new("requester_id", @user.id).to_s
  end

  def group_query(group_key, group_ids)
    Search::Fql::GroupQuery.new(key: group_key, values: group_ids).build_condition
  end

  def assumed_exclude_group_ids
    exclude_group_ids = original_user.unaccessible_group_ids_for_user_or_agent
    exclude_group_ids = exclude_group_ids + user_exclude_group_ids if user_department_head?
    exclude_group_ids.uniq
  end

  def user_exclude_group_ids
    @_user_group_ids ||= @user.unaccessible_group_ids_for_user_or_agent
  end

  def original_user
    @_original_user ||= Thread.current[:original_user_rec]
  end
end
