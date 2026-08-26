# frozen_string_literal: true
module AgentAvailabilityUtil
	def round_robin?
		defined?(@round_robin_enabled) ? @round_robin_enabled : @round_robin_enabled ||= round_robin_feature_enabled? && round_robin_groups?
	end

	def round_robin_feature_enabled?
		manage_agent_availability_privilege? and round_robin_feature?
	end

  def round_robin_feature?(account = Account.current)
		account.features_included?(:round_robin)
	end

  def manage_agent_availability_privilege?(user = User.current)
		user.privilege?(:manage_agent_availability)
	end

	def round_robin_groups?(account = Account.current)
		account.groups.round_robin_groups.any?
	end
end
