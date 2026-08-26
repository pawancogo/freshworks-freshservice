# frozen_string_literal: true
module ApiLeaderboardHelper
  def get_leaders(board_category, category, end_of_search_time)
    search_time = end_of_search_time.in_time_zone(current_account.time_zone)
    send("#{board_category}_scoper", search_time.beginning_of_month, search_time).send(category.eql?(:mvp) ? :all : category).paginate(page: page, per_page: per_page)
  end

  def agents_scoper(start_time, end_time)
    Workspace.current.support_scores.by_performance.user_score({ conditions: ['user_id is not null'] }).created_at_inside(start_time, end_time)
  end

  def groups_scoper(start_time, end_time)
    Workspace.current.support_scores.by_performance.group_score.created_at_inside(start_time, end_time)
  end

  def group_agents_scoper(start_time, end_time)
    Workspace.current.support_scores.by_performance.user_score({ conditions: ['support_scores.group_id = ?', params[:id]] }).created_at_inside(start_time, end_time)
  end
end
