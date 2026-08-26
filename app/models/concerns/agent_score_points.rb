# frozen_string_literal: true
module AgentScorePoints
  extend ActiveSupport::Concern
  included do
    before_update :update_agents_level
    after_save :update_agent_levelup
    after_destroy :remove_agent_score
  end

  def next_level
    return unless points?
    current_context.scoreboard_levels.next_level_for_points(points).first
  end

  def points_incrby(val)
    increment_agent_score(val)
    agent_points_change
  end

  def points
    pts = retrieve_agent_score
    pts.to_i unless pts.nil?
  end
  alias_method :points?, :points

  def remove_agent_score
    BaseRedis.remove_key(agent_score_key)
  end

  private

  def update_agent_levelup
    return unless scoreboard_level_id_updated?
    new_point = current_context.scoreboard_levels.find(scoreboard_level_id).points
    return if level.nil? || ((points ? points : 0) >= new_point)
    SupportScore.add_agent_levelup_score(user, new_point, levelup_context_id)
  end

  def update_agents_level
    return unless agent_points_changed?
    new_level = current_context.scoreboard_levels.level_for_score(points).first
    return if new_level.nil? || (scoreboard_level_id.eql? new_level.id)
    self.level = new_level
  end

  def current_context
    raise NotImplementedError
  end

  def agent_points_change
    raise NotImplementedError
  end

  def agent_points_changed?
    raise NotImplementedError
  end

  def increment_agent_score(value)
    BaseRedis.incrby(agent_score_key, value)
  end

  def retrieve_agent_score
    Account.current.memoize_results("@retrieve_agent_score_#{account_id}_#{user_id}") do
      # added for Agent API fallback scenario.
      pwp = WorkspacePrivilege.find_by(user_id: user_id, workspace_id: Workspace.primary_workspace_display_id)
      pwp.try(:safe_send, :retrieve_agent_score)
    end
  end

  def agent_score_key
    Redis::RedisKeys.multi_key(:agent_score, account_id, user_id)
  end

  def levelup_context_id
    workspace_id
  end
end
