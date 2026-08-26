# frozen_string_literal: true
module Gamification
	module GamificationUtil
  	GAMIFICATION_FEATURES = [:gamification, :gamification_enable]

		def gamification_feature?(account = Account.current)
			account.has_features?(GAMIFICATION_FEATURES)
		end
	end
end
