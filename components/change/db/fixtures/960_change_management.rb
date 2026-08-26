include Itil::ChangeConstants
@account = Account.current

STATE_FLOW_PARAMS = [
  {
    :name => "Minor Change",
    :description => "Minor changes are medium to low impact and medium to low risk changes to execute. These are non-trivial changes that undergo every stage of change lifecycle including CAB approval. Eventually, minor changes are converted to standard changes in future.",
    :condition_data => [
      {
        :name => CHANGE_TYPE,
        :value => TYPE_KEYS_BY_TOKEN[:minor],
        :operator => :is
      }
    ],
    :status => StateMachine::StateFlow::STATES[:active],
    :state_list => [OPEN,PLANNING,APPROVAL,PENDING_RELEASE,PENDING_REVIEW,CLOSED]
  },
  {
    :name => "Standard Change",
    :description => "Standard changes are pre-approved by the CAB and have low impact & low risk. These changes occur at regular interval and follow a standard template.",
    :condition_data => [
      {
        :name => CHANGE_TYPE,
        :value => TYPE_KEYS_BY_TOKEN[:standard],
        :operator => :is
      }
    ],
    :status => StateMachine::StateFlow::STATES[:active],
    :state_list => [OPEN,PENDING_RELEASE,PENDING_REVIEW,CLOSED]
  },
  {
    :name => "Major Change",
    :description => "Major change is a high impact and high risk change to production systems. This requires CAB approval as well as management approval. This has significant impact on ongoing business operations and may have financial implications.",
    :condition_data => [
      {
        :name => CHANGE_TYPE,
        :value => TYPE_KEYS_BY_TOKEN[:major],
        :operator => :is
      }
    ],
    :status => StateMachine::StateFlow::STATES[:active],
    :state_list => [OPEN,PLANNING,APPROVAL,PENDING_RELEASE,PENDING_REVIEW,CLOSED]
  },
  {
    :name => "Emergency Change",
    :description => "Emergency changes are unexpected interruptions that need to be fixed as quick as possible. This does not follow the conventional workflow whereas retrospective RFC is created post implementation. Emergency CAB (ECAB) is responsible to manage approvals. Review is completed later to avoid potential infrastructure risks in future and detailed documentation is done post implementation.",
    :condition_data => [
      {
        :name => CHANGE_TYPE,
        :value => TYPE_KEYS_BY_TOKEN[:emergency],
        :operator => :is
      }
    ],
    :status => StateMachine::StateFlow::STATES[:active],
    :state_list => [OPEN,APPROVAL,PENDING_RELEASE,PENDING_REVIEW,CLOSED]
  }
]

STATE_TRANSITION_PARAMS = {
    "Minor Change" => [
        {
          :from_state => OPEN,
          :to_state => PLANNING,
          :entry_criteria => [{:fields=>{:"group"=>{:name=>"group_id", :value=>"", :operator=>"is_not"},
                                         :"agent"=>{:name=>"owner_id", :value=>"", :operator=>"is_not"}}}]
        },
        {
          :from_state => PLANNING,
          :to_state => APPROVAL,
          :entry_criteria => [{:name=>"change_reason", :value=>"", :operator=>"is_not"},
                              {:name=>"change_impact", :value=>"", :operator=>"is_not"},
                              {:name=>"change_plan", :value=>"", :operator=>"is_not"},
                              {:name=>"backout_plan", :value=>"", :operator=>"is_not"},
                              {:fields=>{:"group"=>{:name=>"group_id", :value=>"", :operator=>"is_not"},
                                         :"agent"=>{:name=>"owner_id", :value=>"", :operator=>"is_not"}}}]
        },
        {
          :from_state => APPROVAL,
          :to_state => PENDING_RELEASE,
          :entry_criteria => [{:name=>"approval_status", :value=> Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], :operator=>"is"},
                              {:name=>"change_reason", :value=>"", :operator=>"is_not"},
                              {:name=>"change_impact", :value=>"", :operator=>"is_not"},
                              {:name=>"change_plan", :value=>"", :operator=>"is_not"},
                              {:name=>"backout_plan", :value=>"", :operator=>"is_not"},
                              {:fields=>{:"group"=>{:name=>"group_id", :value=>"", :operator=>"is_not"},
                                         :"agent"=>{:name=>"owner_id", :value=>"", :operator=>"is_not"}}}]
        },
        {
          :from_state => PENDING_RELEASE,
          :to_state => PENDING_REVIEW,
          :entry_criteria => [{:name=>"change_reason", :value=>"", :operator=>"is_not"},
                              {:name=>"change_impact", :value=>"", :operator=>"is_not"},
                              {:name=>"change_plan", :value=>"", :operator=>"is_not"},
                              {:name=>"backout_plan", :value=>"", :operator=>"is_not"},
                              {:fields=>{:"group"=>{:name=>"group_id", :value=>"", :operator=>"is_not"},
                                         :"agent"=>{:name=>"owner_id", :value=>"", :operator=>"is_not"}}}]
        },
        {
          :from_state => PENDING_REVIEW,
          :to_state => CLOSED,
          :entry_criteria => [{:name=>"itil_tasks::status", :value=>3, :operator=>"is"},
                              {:name=>"change_reason", :value=>"", :operator=>"is_not"},
                              {:name=>"change_impact", :value=>"", :operator=>"is_not"},
                              {:name=>"change_plan", :value=>"", :operator=>"is_not"},
                              {:name=>"backout_plan", :value=>"", :operator=>"is_not"},
                              {:fields=>{:"group"=>{:name=>"group_id", :value=>"", :operator=>"is_not"},
                                         :"agent"=>{:name=>"owner_id", :value=>"", :operator=>"is_not"}}}]
        }

    ],
    "Major Change" => [
        {
          :from_state => OPEN,
          :to_state => PLANNING,
          :entry_criteria => [{:fields=>{:"group"=>{:name=>"group_id", :value=>"", :operator=>"is_not"},
                                         :"agent"=>{:name=>"owner_id", :value=>"", :operator=>"is_not"}}}]
        },
        {
          :from_state => PLANNING,
          :to_state => APPROVAL,
          :entry_criteria => [{:name=>"change_reason", :value=>"", :operator=>"is_not"},
                              {:name=>"change_impact", :value=>"", :operator=>"is_not"},
                              {:name=>"change_plan", :value=>"", :operator=>"is_not"},
                              {:name=>"backout_plan", :value=>"", :operator=>"is_not"},
                              {:fields=>{:"group"=>{:name=>"group_id", :value=>"", :operator=>"is_not"},
                                         :"agent"=>{:name=>"owner_id", :value=>"", :operator=>"is_not"}}}]
        },
        {
          :from_state => APPROVAL,
          :to_state => PENDING_RELEASE,
          :entry_criteria => [{:name=>"approval_status", :value=> Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], :operator=>"is"},
                              {:name=>"change_reason", :value=>"", :operator=>"is_not"},
                              {:name=>"change_impact", :value=>"", :operator=>"is_not"},
                              {:name=>"change_plan", :value=>"", :operator=>"is_not"},
                              {:name=>"backout_plan", :value=>"", :operator=>"is_not"},
                              {:fields=>{:"group"=>{:name=>"group_id", :value=>"", :operator=>"is_not"},
                                         :"agent"=>{:name=>"owner_id", :value=>"", :operator=>"is_not"}}}]
        },
        {
          :from_state => PENDING_RELEASE,
          :to_state => PENDING_REVIEW,
          :entry_criteria => [{:name=>"change_reason", :value=>"", :operator=>"is_not"},
                              {:name=>"change_impact", :value=>"", :operator=>"is_not"},
                              {:name=>"change_plan", :value=>"", :operator=>"is_not"},
                              {:name=>"backout_plan", :value=>"", :operator=>"is_not"},
                              {:fields=>{:"group"=>{:name=>"group_id", :value=>"", :operator=>"is_not"},
                                         :"agent"=>{:name=>"owner_id", :value=>"", :operator=>"is_not"}}}]
        },
        {
          :from_state => PENDING_REVIEW,
          :to_state => CLOSED,
          :entry_criteria => [{:name=>"itil_tasks::status", :value=>3, :operator=>"is"},
                              {:name=>"change_reason", :value=>"", :operator=>"is_not"},
                              {:name=>"change_impact", :value=>"", :operator=>"is_not"},
                              {:name=>"change_plan", :value=>"", :operator=>"is_not"},
                              {:name=>"backout_plan", :value=>"", :operator=>"is_not"},
                              {:fields=>{:"group"=>{:name=>"group_id", :value=>"", :operator=>"is_not"},
                                         :"agent"=>{:name=>"owner_id", :value=>"", :operator=>"is_not"}}}]
        }

    ],
    "Standard Change" => [
        {
          :from_state => OPEN,
          :to_state => PENDING_RELEASE,
          :entry_criteria => [{:name=>"change_reason", :value=>"", :operator=>"is_not"},
                              {:name=>"change_impact", :value=>"", :operator=>"is_not"},
                              {:name=>"change_plan", :value=>"", :operator=>"is_not"},
                              {:name=>"backout_plan", :value=>"", :operator=>"is_not"},
                              {:fields=>{:"group"=>{:name=>"group_id", :value=>"", :operator=>"is_not"},
                                         :"agent"=>{:name=>"owner_id", :value=>"", :operator=>"is_not"}}}]
        },
        {
          :from_state => PENDING_RELEASE,
          :to_state => PENDING_REVIEW,
          :entry_criteria => [{:name=>"change_reason", :value=>"", :operator=>"is_not"},
                              {:name=>"change_impact", :value=>"", :operator=>"is_not"},
                              {:name=>"change_plan", :value=>"", :operator=>"is_not"},
                              {:name=>"backout_plan", :value=>"", :operator=>"is_not"},
                              {:fields=>{:"group"=>{:name=>"group_id", :value=>"", :operator=>"is_not"},
                                         :"agent"=>{:name=>"owner_id", :value=>"", :operator=>"is_not"}}}]
        },
        {
          :from_state => PENDING_REVIEW,
          :to_state => CLOSED,
          :entry_criteria => [{:name=>"itil_tasks::status", :value=>3, :operator=>"is"},
                              {:name=>"change_reason", :value=>"", :operator=>"is_not"},
                              {:name=>"change_impact", :value=>"", :operator=>"is_not"},
                              {:name=>"change_plan", :value=>"", :operator=>"is_not"},
                              {:name=>"backout_plan", :value=>"", :operator=>"is_not"},
                              {:fields=>{:"group"=>{:name=>"group_id", :value=>"", :operator=>"is_not"},
                                         :"agent"=>{:name=>"owner_id", :value=>"", :operator=>"is_not"}}}]
        }

    ],
    "Emergency Change" => [
        {
          :from_state => OPEN,
          :to_state => APPROVAL,
          :entry_criteria => [{:fields=>{:"group"=>{:name=>"group_id", :value=>"", :operator=>"is_not"},
                                         :"agent"=>{:name=>"owner_id", :value=>"", :operator=>"is_not"}}}]
        },
        {
          :from_state => APPROVAL,
          :to_state => PENDING_RELEASE,
          :entry_criteria => [{:name=>"approval_status", :value=> Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], :operator=>"is"},
                              {:fields=>
                                   {:"requester"=>{:name=>"requester_id", :value=>"", :operator=>"is_not"},
                                    :"subject"=>{:name=>"subject", :value=>"", :operator=>"is_not"},
                                    :"change_type"=>{:name=>"change_type", :value=>"", :operator=>"is_not"},
                                    :"status"=>{:name=>"status", :value=>"", :operator=>"is_not"},
                                    :"priority"=>{:name=>"priority", :value=>"", :operator=>"is_not"},
                                    :"impact"=>{:name=>"impact", :value=>"", :operator=>"is_not"},
                                    :"risk"=>{:name=>"risk", :value=>"", :operator=>"is_not"},
                                    :"group"=>{:name=>"group_id", :value=>"", :operator=>"is_not"},
                                    :"agent"=>{:name=>"owner_id", :value=>"", :operator=>"is_not"},
                                    :"description"=>{:name=>"description", :value=>"", :operator=>"is_not"},
                                    :"planned_start_date"=>{:name=>"planned_start_date", :value=>"", :operator=>"is_not"},
                                    :"planned_end_date"=>{:name=>"planned_end_date", :value=>"", :operator=>"is_not"}}}]
        },
        {
          :from_state => PENDING_RELEASE,
          :to_state => PENDING_REVIEW,
          :entry_criteria => [{:fields=>
                                   {:"requester"=>{:name=>"requester_id", :value=>"", :operator=>"is_not"},
                                    :"subject"=>{:name=>"subject", :value=>"", :operator=>"is_not"},
                                    :"change_type"=>{:name=>"change_type", :value=>"", :operator=>"is_not"},
                                    :"status"=>{:name=>"status", :value=>"", :operator=>"is_not"},
                                    :"priority"=>{:name=>"priority", :value=>"", :operator=>"is_not"},
                                    :"impact"=>{:name=>"impact", :value=>"", :operator=>"is_not"},
                                    :"risk"=>{:name=>"risk", :value=>"", :operator=>"is_not"},
                                    :"group"=>{:name=>"group_id", :value=>"", :operator=>"is_not"},
                                    :"agent"=>{:name=>"owner_id", :value=>"", :operator=>"is_not"},
                                    :"description"=>{:name=>"description", :value=>"", :operator=>"is_not"},
                                    :"planned_start_date"=>{:name=>"planned_start_date", :value=>"", :operator=>"is_not"},
                                    :"planned_end_date"=>{:name=>"planned_end_date", :value=>"", :operator=>"is_not"}}}]
        },
        {
          :from_state => PENDING_REVIEW,
          :to_state => CLOSED,
          :entry_criteria => [{:name=>"itil_tasks::status", :value=>3, :operator=>"is"},
                              {:fields=>
                                   {:"requester"=>{:name=>"requester_id", :value=>"", :operator=>"is_not"},
                                    :"subject"=>{:name=>"subject", :value=>"", :operator=>"is_not"},
                                    :"change_type"=>{:name=>"change_type", :value=>"", :operator=>"is_not"},
                                    :"status"=>{:name=>"status", :value=>"", :operator=>"is_not"},
                                    :"priority"=>{:name=>"priority", :value=>"", :operator=>"is_not"},
                                    :"impact"=>{:name=>"impact", :value=>"", :operator=>"is_not"},
                                    :"risk"=>{:name=>"risk", :value=>"", :operator=>"is_not"},
                                    :"group"=>{:name=>"group_id", :value=>"", :operator=>"is_not"},
                                    :"agent"=>{:name=>"owner_id", :value=>"", :operator=>"is_not"},
                                    :"description"=>{:name=>"description", :value=>"", :operator=>"is_not"},
                                    :"planned_start_date"=>{:name=>"planned_start_date", :value=>"", :operator=>"is_not"},
                                    :"planned_end_date"=>{:name=>"planned_end_date", :value=>"", :operator=>"is_not"}}}]
        }
    ]
  }

ActsAsTenant.current_tenant = @account
system_user = @account.system_user_from_cache
field_info = Itil::LifecycleCreationUtils.fetch_field_info
STATE_FLOW_PARAMS.each do |state_flow_param|
  state_flow = Itil::LifecycleCreationUtils.create_state_flow(state_flow_param, system_user)
  STATE_TRANSITION_PARAMS[state_flow.name].each do |state_transition_param|
    Itil::LifecycleCreationUtils.create_state_transitions(state_flow,state_transition_param, field_info)
  end
end
