# frozen_string_literal: true

class Search::ArticleQueryBuilder
  def related_articles
    freshquery = " (#{Solution::Language.freshquery(Solution::Language.current_language, true)}) AND (#{article_visibilities}) AND #{article_categories} "
    freshquery += "AND deleted:false " if Account.current&.er_solution_soft_delete?
    Search::Fql.with_non_arch_ws_cond(freshquery, restrict_to_portal: ::Account.current&.esm_multiple_portals_itsm?)
  end

  def article_visibilities
    return visibility_query(:anyone) unless current_user
    if current_user.agent?
      "( #{agent_visibility} #{can_view_all_solutions?} #{workspaces_query} )"
    else
      "( #{user_visibility} #{department_query} #{requester_group_query} #{workspaces_query})"
    end
  end

  private

  def article_categories
    "( #{Search::Utils.build_freshquery({'folder_category_id': WorkspaceStrategies::Helpers::Solution.fetch(:support_category_ids, current_portal) })} )"
  end

  def department_query
    return if current_user.department_ids.blank?
    "OR ( #{visibility_query(:departments)} AND ( #{Search::Utils.build_freshquery({"group_folder_department_ids":current_user.department_ids})} ) )"
  end

  def requester_group_query
    return if current_user.requester_group_ids.blank?
    "OR ( #{visibility_query(:requester_groups)} AND ( #{Search::Utils.build_freshquery({"group_folder_requester_group_ids":current_user.requester_group_ids})} ) )"
  end

  def workspaces_query
    WorkspaceStrategies::Helpers::Freshquery::Solution.fetch(:related_articles_ws_query)
  end

  def agent_group_query
    return if current_user.agent_group_ids.blank?
    "OR ( #{visibility_query(:groups)} AND ( #{Search::Utils.build_freshquery({"group_folder_group_ids":current_user.agent_group_ids})} ) )"
  end

  def agent_visibility
    "#{user_visibility} OR #{visibility_query(:agents)} OR #{visibility_query(:departments)} OR #{visibility_query(:requester_groups)}"
  end

  def user_visibility
    "#{visibility_query(:anyone)} OR #{visibility_query(:logged_users)}"
  end

  def visibility_query(visibility)
    "folder_visibility:#{Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[visibility]}"
  end

  def can_view_all_solutions?
    current_user.can_view_all_solutions? ? "OR #{visibility_query(:groups)} " : " #{agent_group_query}"
  end

  def current_user
    @_current_user ||= User.current
  end

  def current_portal
    @_current_portal ||= Portal.current || Account.current.main_portal_from_cache
  end
end
