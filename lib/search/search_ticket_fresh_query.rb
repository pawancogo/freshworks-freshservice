# frozen_string_literal: true
class Search::SearchTicketFreshQuery
  # 1. When agent assumes a requester
  #    a. if requester is a department head
  #    	- (exclude all restricted groups && department_id: 1,2,3)
  #    b. not a department head
  #        - (exclude only agent's restricted groups) Example: If agent restricted from 1,2,3, pass group_id not in (1,2,3)
  # 2. When agent1 assumes agent2
  # 	a. if agent2 is a department head
  #    	- (exclude agent1 and agent2 restricted groups) && (department_id: 1,2,3)
  #    b. not a department head
  # 	- (exclude only agent1's restricted groups) Example: If agent1 restricted from 1,2,3, pass group_id not in (1,2,3)
  # # 3. No User Assumed
  #     1. When the logged in user is a department_head
  #           - if user is restricted from Group ID 1,2,3, pass group_id not in (1,2,3)
  #     2. else no group_id filter
  def initialize
    @account = Account.current
    @user = User.current
  end

  def call
    Thread.current[:original_user_rec].present? ? assumed_identity_freshquery : current_user_freshquery
  end

  private

  def assumed_identity_freshquery
    Search::AssumedUserFreshQuery.new.call
  end

  def current_user_freshquery
    dept_head_freshquery if user_department_head?
  end

  def dept_head_freshquery
    requester_query + " OR ((" + @user.department_query + ") AND (" + user_group_query + "))"
  end

  def user_group_query
    group_query('-group_id', @user.unaccessible_group_ids_for_user_or_agent)
  end

  def user_department_head?
    return @_user_department_head if defined?(@_user_department_head)
    @_user_department_head = @user && @account.secret_groups_enabled? && @user.privilege?(:department_head) && @user.departments.present?
  end

  def group_query(group_key, group_ids)
    Search::Fql::GroupQuery.new(key: group_key, values: group_ids).build_condition
  end

  def requester_query
    Search::Fql.new("requester_id", @user.id).to_s
  end
end
