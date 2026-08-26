class ScoreboardRating < ApplicationRecord
  self.primary_key = :id
  
  include Gamification::Scoreboard::Constants
  include ::UtilityConcerns::CentralService
 
  belongs_to_account
  belongs_to :workspace, class_name: 'Workspace', primary_key: :display_id, inverse_of: :scoreboard_ratings


  central_publishable central_target: :scoreboard_rating, blueprint: ScoreboardRatingBlueprint
  
  # We are not doing any validation here, whether the ticket is actually resolved or
  # resolved_at is not null and stuffs like that.
  # It is helpdesk module's responsibility.
  def self.resolution_speed(ticket, resolved_at)
    
    resolved_at = Time.zone.parse(resolved_at.to_s)

    (resolved_at < 1.hour.since(ticket.created_at)) ? FAST_RESOLUTION : ( (resolved_at < 
      ticket.due_by) ? ON_TIME_RESOLUTION : LATE_RESOLUTION )
  end

  def resolution_name
    RESOLUTION_TOKEN_BY_KEY[resolution_speed]
  end

  def workspace
    Workspace.current_workspace(workspace_id)
  end

  def check_model_changes?
    true
  end

  def push_to_central_v2?
    @central_changes.present?
  end
end
