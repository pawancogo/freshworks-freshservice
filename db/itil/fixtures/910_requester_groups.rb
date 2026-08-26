account = Account.current

user = account.all_users.find_by_email(Helpdesk::EMAIL[:default_requester_email])
if user
  user.job_title = "Manager"
  user.update_columns(job_title: "Manager") #to avoid duplicate entries in requester group mappings
end
unless account.cloned_account?
itil_modules_included = account.features_included?(:itil_modules)

departments_arr = account.departments.select("id").where(name: ['Finance', 'HR']).order(:name)

requester_groups = [
	{
		:name => "Managers",
		account_id: account.id,
		:filter_data => {
			:match_type => "all",
			:filters => [{"name" => "job_title", "operator" => "includes_any", "value" => ["Manager"]}]
		}
	},
	{
		:name => "HR Team",
		account_id: account.id,
		:filter_data => {
			:match_type => "all",
			:filters => [{"name" => "departments", "operator" => "includes_any", "value" => departments_arr[1].id.to_s}]
		}
	},
	{
		:name => "Finance Team",
		account_id: account.id,
		:filter_data => {
			:match_type => "all",
			:filters => [{"name" => "departments", "operator" => "includes_any", "value" => departments_arr[0].id.to_s}]
		}
	}
]
if itil_modules_included
	requester_groups += [{
		name: 'Change Requesters',
		account_id: account.id,
		filter_data: {
			match_type: 'all',
			filters: [{'name' => 'job_title', 'operator' => 'includes_any', 'value' => ['Manager']}]
		}
	}]
end
	Itil::RequesterGroup.seed_many(:name, :account_id, requester_groups)
end
