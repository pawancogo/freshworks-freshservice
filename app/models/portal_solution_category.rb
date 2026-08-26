class PortalSolutionCategory < ApplicationRecord

  self.primary_key = :id
	belongs_to_account
	belongs_to :portal
	belongs_to :solution_category, :class_name => 'Solution::Category'
	include ::SupportPortalCacheUpdation

	acts_as_list scope: [:account_id, :portal_id]

	delegate :name, :to => :solution_category
end