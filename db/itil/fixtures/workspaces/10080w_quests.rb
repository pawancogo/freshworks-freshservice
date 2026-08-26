def self.workspace_id
  Current.workspace_creation_seeding[:workspace_id]
end

def self.account
  Account.current
end

def self.seed_quest_data
  Quest.seed_many(:account_id, :badge_id, :workspace_id, Gamification::Quests::Seed::DEFAULT_DATA.map do |quest|
                    {
                      account_id: account.id,
                      name: quest[:name],
                      description: quest[:description],
                      category: quest[:category],
                      sub_category: quest[:sub_category],
                      active: quest[:active],
                      points: quest[:points],
                      badge_id: quest[:badge_id],
                      filter_data: quest[:filter_data],
                      quest_data: quest[:quest_data],
                      workspace_id: workspace_id
                    }
                  end
                  )
end

begin
  self.seed_quest_data
rescue => e
  Rails.logger.info "Workspace Fixtures failed while seeding quest #{e&.message} and backtrace #{e&.backtrace}"
end
