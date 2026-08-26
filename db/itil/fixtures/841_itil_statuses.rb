account = Account.current
unless account.cloned_account?
problem_field = account.problem_fields.find_by(field_type: "default_status")

Itil::Status.seed_many(:account_id, :status_id, :custom_field_id,
	Itil::ProblemConstants::DEFAULT_STATUSES.each_with_index.inject([]) do |arr, (hash, index)|
		arr << { status_id: hash[0], name: I18n.t("itil.problem.status.#{hash[1]}"), is_default: true, account_id: account.id, custom_field_id: problem_field.id, custom_field_type: "Itil::ProblemField", position: index + 1, sla_timer: Itil::ProblemConstants::DEFAULT_SLA_TIMER[hash[0]] }
	end
)

change_field = account.change_fields.find_by(field_type: "default_status")
Itil::Status.seed_many(:account_id, :status_id, :custom_field_id,
	Itil::ChangeConstants::DEFAULT_STATUSES.each_with_index.inject([]) do |arr, (hash, index)|
		arr << { status_id: hash[0], name: I18n.t("itil.change.status.#{hash[1]}"), is_default: true, account_id: account.id, custom_field_id: change_field.id, custom_field_type: "Itil::ChangeField", position: index + 1, sla_timer: Itil::ChangeConstants::DEFAULT_SLA_TIMER[hash[0]] }
end
)

release_field = account.release_fields.find_by(field_type: "default_status")
Itil::Status.seed_many(:account_id, :status_id, :custom_field_id,
	Itil::ReleaseConstants::DEFAULT_STATUSES.each_with_index.inject([]) do |arr, (hash, index)|
		arr << {:status_id => hash[0], :name => I18n.t("itil.release.status.#{hash[1]}"), :is_default => true, :account_id => account.id, :custom_field_id => release_field.id, :custom_field_type => "Itil::ReleaseField", :position => index+1}
end
)
end
