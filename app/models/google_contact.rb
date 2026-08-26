class GoogleContact < ApplicationRecord
  self.primary_key = :id

	belongs_to_account
  belongs_to :user
  belongs_to :google_account, :class_name=>"Integrations::GoogleAccount", :autosave=>false
  attr_accessor :google_group_ids
  before_create :set_account_id

  private
  	def set_account_id
    	self.account_id = google_account.account_id
  	end
end
