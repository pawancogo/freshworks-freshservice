account = Account.current

unless account.workflow_enabled?
VaRule.seed_many(:account_id, :name, :rule_type, [
    [ "Close all the associated tickets - Sample Problem Observer rule", 
      "When a Problem is closed, this rule will be triggered and it will close all the associated tickets. ",
      Va::Config::PROBLEM_OBSERVER_RULE,
      1,
      {
        :events => [
                      { :name => 'status' ,:from => "--" , :to => "3" }
                    ],
        :performer => { :type => RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:agent] },
        :conditions => [],
        :target => "Associated tickets"
      },
      [ 
        { :name => "status", :value => "5" }
      ]
    ],

    [ "Close all the associated problems - Sample Change Observer rule", 
      "When a Change is closed, this rule will be triggered and it will close all the associated problems.",
      Va::Config::CHANGE_OBSERVER_RULE,
      1,
      {
        :events => [
                      { :name => 'status' ,:from => "--" , :to => "6" }
                    ],
        :performer => { :type => RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:agent] },
        :conditions => [],
        :target => "Associated problems"
      },
      [
        { :name => "status", :value => "3" }
      ]
    ],
    [ "Close all the associated changes - Sample Release Observer rule", 
      "When a Release is closed, this rule will be triggered and it will close all the associated changes. ",
      Va::Config::RELEASE_OBSERVER_RULE,
      1,
      {
        :events => [
                      { :name => 'status' ,:from => "--" , :to => "5" }
                    ],
        :performer => { :type => RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:agent] },
        :conditions => [],
        :target => "Associated changes"
      },
      [ 
        { :name => "status", :value => "6" }
      ]
    ]
  ].map do |f|
    {
      :account_id => account.id,
      :rule_type => f[2],
      :active => true,
      :match_type => 'any',
      :name => f[0],
      :description => f[1],
      :position => f[3],
      :filter_data => f[4],
      :action_data => f[5]
    }
  end
)
end

