class AchievedQuest < ApplicationRecord

  self.primary_key = :id
  belongs_to_account
  
  belongs_to :user
  belongs_to :quest
end
