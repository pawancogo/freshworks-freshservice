# frozen_string_literal: true
module FeatureDependents
	extend ActiveSupport::Concern

	included do
		after_create :dependent_updates, :unless => :plan_change?
		after_destroy :dependent_destroys, :unless => :plan_change?
	end

	private

		def dependent_updates
			Account::DEPENDANT_FEATURES[self.to_sym].each do |f|
				self.account.features.send(f).create unless self.account.features_included?(f)
			end
		end

		def dependent_destroys
			Account::DEPENDANT_FEATURES[self.to_sym].each do |f|
				self.account.features.send(f).destroy unless self.account.permissible_plan?(f) 
			end
		end
		
		def plan_change?
			Thread.current["plan_change_#{self.account_id}"]
		end

end