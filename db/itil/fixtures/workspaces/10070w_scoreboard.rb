def self.workspace_id
  Current.workspace_creation_seeding[:workspace_id]
end

def self.account
  Account.current
end

def self.seed_scoreboard_rating_data
  ScoreboardRating.seed_many(:account_id, :resolution_speed, :workspace_id, [
      [ Gamification::Scoreboard::Constants::FAST_RESOLUTION, 10 ],
      [ Gamification::Scoreboard::Constants::ON_TIME_RESOLUTION, 5 ],
      [ Gamification::Scoreboard::Constants::LATE_RESOLUTION, -5 ],
      [ Gamification::Scoreboard::Constants::FIRST_CALL_RESOLUTION, 5 ],
      [ Gamification::Scoreboard::Constants::HAPPY_CUSTOMER, 10 ],
      [ Gamification::Scoreboard::Constants::UNHAPPY_CUSTOMER, -10 ]
    ].map do |f|
      {
        account_id: account.id,
        resolution_speed: f[0],
        score: f[1],
        workspace_id: workspace_id
      }
    end
  )
end

def self.seed_scoreboard_level_data
  ScoreboardLevel.seed_many(:account_id, :name, :points, :workspace_id,
    ScoreboardLevel::LEVELS_SEED_DATA.map do |level|
      {
        account_id: account.id,
        name: level[0],
        points: level[1],
        workspace_id: workspace_id
      }
    end 
  )
end

begin
  seed_scoreboard_rating_data
  seed_scoreboard_level_data if !Thread.current[:sandbox_data_migration] && !Thread.current[:account_clone]
rescue => e
  Rails.logger.info "Workspace Fixtures failed while seeding scoreboard #{e&.message} and backtrace #{e&.backtrace}"
end
