class EmployeeOnboardingFeature < Features::Feature

	include Itil::OthersRedis
	include ::FeatureConcerns::TicketSources
	include Reports::Freshvisuals::ConfigPublisher

	after_commit :seed_data, on: [:create]
	after_destroy :remove_data

	private

	def remove_data
		self.account.clear_onboarding_groups_from_cache
	end

	def seed_data
		return true if account.new_signup? # do not seed again during signup
		remove_others_sorted_key(Itil::RedisKeys::EMPLOYEE_ONBOARDING_DATA_DROP, account.id) && return
		self.account.make_current unless Account.current == self.account
		SidekiqWorker.enqueue(PopulateWorkspaceData, { account_id: account.id, fixture_path: Workspace::ITIL_WORKSPACE_FIXTURE_PATHS, workspace_level_filter: ['10970w_employee_onboarding_template.rb'], account_level_filter: ['965_employee_onboarding_forms.rb'] })
	end
	
	def source_token
		:onboarding
	end

end