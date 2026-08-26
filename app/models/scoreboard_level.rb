class ScoreboardLevel < ApplicationRecord
  self.primary_key = :id

  include ::UtilityConcerns::CentralService

  belongs_to_account
  belongs_to :workspace, class_name: 'Workspace', primary_key: :display_id, inverse_of: :scoreboard_ratings

  central_publishable central_target: :scoreboard_level, blueprint: ScoreboardLevelBlueprint

  LEVELS_SEED_DATA_MAP = [
      [ 'gamification.levels.beginner',       100, :beginner ],
      [ 'gamification.levels.intermediate',  2500, :intermediate ],
      [ 'gamification.levels.professional', 10000, :professional ],
      [ 'gamification.levels.expert',       25000, :expert ],
      [ 'gamification.levels.master',       50000, :master ],
      [ 'gamification.levels.guru',        100000, :guru ]
  ]

  LEVELS_SEED_DATA = ScoreboardLevel::LEVELS_SEED_DATA_MAP.map { |seed_data| [I18n.t(seed_data[0]), seed_data[1]] }

  LEVELS_HASH = Hash[ScoreboardLevel::LEVELS_SEED_DATA_MAP.map { |seed_data| [seed_data[2], I18n.t(seed_data[0], locale: :en)] }]

  scope :level_for_score, lambda { | score |
    where([ 'points <= ?', score ]).limit(1).order('points DESC')
  }

  scope :next_level_for_points, lambda { |points|
    where([ 'points > ?', points ]).limit(1).order('points ASC')
  }

  scope :level_up_for, lambda { |level|
    where(['id = ? or points > ?', level, level.points ]).order('points ASC') if level
  }

  def name
    I18n.t("gamification.levels.#{read_attribute(:name).downcase}")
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
