# encoding: utf-8
class ChatbotSetting < ApplicationRecord
  self.primary_key = :id
  belongs_to_account
end
