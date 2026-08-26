account = Account.current

workspace_id_filter_data = {'condition' => 'workspace_id', 'operator' => 'is_in', 'value' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }

def self.deleted_condition(input)
  { 'condition' => 'deleted', 'operator' => 'is', 'value' => input}
end

def self.create_at_condition(input)
  { 'condition' => 'created_at', 'operator' => 'is_greater_than', 'value' => input}
end

def self.change_default_custom_filters
  {
    'My Changes' =>  [{ 'condition' => 'owner_id', 'operator' => 'is_in', 'value' => '0'}, deleted_condition(false), create_at_condition('six_months')],
    'My Closed Changes' => [{ 'condition' => 'status', 'operator' => 'is_in', 'value' => "#{Itil::ChangeConstants::CLOSED}"}, { 'condition' => 'owner_id', 'operator' => 'is_in', 'value' => '0'}, deleted_condition(false), create_at_condition('six_months')],
    'My Approved Changes' => [{ 'condition' => 'approval_status', 'operator' => 'is_in', 'value' => "#{Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]}"}, { 'condition' => 'owner_id', 'operator' => 'is_in', 'value' => '0'}, deleted_condition(false), create_at_condition('six_months')],
    'My Unapproved Changes' => [{ 'condition' => 'approval_status', 'operator' => 'is_in', 'value' => "#{Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]},#{Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]},#{Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]}"}, { 'condition' => 'owner_id', 'operator' => 'is_in', 'value' => '0'}, deleted_condition(false), create_at_condition('six_months')]
  }
end

def self.problem_default_custom_filters
  {
    'My Problems' =>  [{ 'condition' => 'owner_id', 'operator' => 'is_in', 'value' => '0'}, deleted_condition(false), create_at_condition('six_months')],
    'My Closed Problems' => [{ 'condition' => 'status', 'operator' => 'is_in', 'value' => "#{Itil::ProblemConstants::CLOSED}"}, { 'condition' => 'owner_id', 'operator' => 'is_in', 'value' => '0'}, deleted_condition(false), create_at_condition('six_months')]
  }
end

def self.release_default_custom_filters
  {
    'My Releases' =>  [{ 'condition' => 'owner_id', 'operator' => 'is_in', 'value' => '0'}, deleted_condition(false), create_at_condition('six_months')],
    'My Completed Releases' => [{ 'condition' => 'status', 'operator' => 'is_in', 'value' => "#{Itil::ReleaseConstants::COMPLETED}"}, { 'condition' => 'owner_id', 'operator' => 'is_in', 'value' => '0'}, deleted_condition(false), create_at_condition('six_months')]
  }
end

Itil::Filters::CustomChangeFilter.seed_many(:account_id, :workspace_id, :name,
  change_default_custom_filters.map do |name, filter_data|
    filter_data.insert(0, workspace_id_filter_data)
    ch_filter = {
                  account_id: account.id,
                  name: "#{name}",
                  match: :and,
                  model_class_name: 'Itil::Change',
                  query_hash: filter_data,
                  visibility: {
                                    visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents],
                                    user_id: account.technicians.first.id
                                  }
                }
    ch_filter[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    ch_filter
  end
)

Itil::Filters::CustomProblemFilter.seed_many(:account_id, :workspace_id, :name,
  problem_default_custom_filters.map do |name, filter_data|
    filter_data.insert(0, workspace_id_filter_data)
    pr_filter = {
                  account_id: account.id,
                  name: "#{name}",
                  match: :and, model_class_name: 'Itil::Problem',
                  query_hash: filter_data,
                  visibility: {visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents],
                                  user_id: account.technicians.first.id}
                }
    pr_filter[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    pr_filter
  end
)

Itil::Filters::CustomReleaseFilter.seed_many(:account_id, :workspace_id, :name,
release_default_custom_filters.map do |name, filter_data|
  filter_data.insert(0, workspace_id_filter_data)
  rl_filter = {
                account_id: account.id,
                name: "#{name}",
                match: :and,
                model_class_name: 'Itil::Release',
                query_hash: filter_data,
                visibility: {visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents],
                                user_id: account.technicians.first.id}
              }
  rl_filter[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
  rl_filter
end
)
