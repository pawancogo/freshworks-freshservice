module IntegratedApplicationMethods

  def get_slack_config slack_channel
    {
        :status => Workflow::STATES[:inactive],
        :position => 6,
        :module_id => 1,
        :additional_config => {1=> {:c=>"1", :r=>"1"}, 20001=> {:c=>"2", :r=>"1"}, 40001=> {:c=>"3", :r=>"1"}},
        :events => [
            {
                :wf_node => 1,
                :data => {:performer=> {:type=>1}, :events=> [{:name=>"status", :from=>"--", :to=>"#{::Ticket::TicketField::TicketStatus::RESOLVED}"}]},
                :label => "Status is changed from any status to resolved",
                :flow => {1=>20001, 20001=> {1=>40001}},
                :nodes => [
                    {
                        :wf_node => 20001,
                        :data => {:all=> [{:evaluate_on=>"ticket", :name=>"priority", :operator=>"is", :value=>"#{TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]}"}]},
                        :label => "Priority is high"
                    },
                    {
                        :wf_node => 40001,
                        :data => {:target=>"ticket", :actions=> [{:name=>"Integrations::RuleActionHandler", :push_to=>"#{slack_channel}", :slack_text=>"slack integrated", :value=>"slack_trigger"}]},
                        :label => "Send to slack"
                    },
                ]
            }
        ]
    }
  end

  def get_pagerduty_config
    {
        :status => Workflow::STATES[:inactive],
        :position => 7,
        :module_id => 1,
        :additional_config => {1=> {:c=>"1", :r=>"1"}, 20001=> {:c=>"2", :r=>"1"}, 40001=> {:c=>"3", :r=>"1"}},
        :events => [
            {
                :wf_node => 1,
                :data => {:performer=> {:type=>1}, :events=> [{:name=>"ticket_action", :value=>"create"}]},
                :label => "Ticket is raised",
                :flow => {1=>20001, 20001=> {1=>40001}},
                :nodes => [
                    {
                        :wf_node => 20001,
                        :data => {:any=> [
                            {
                                :evaluate_on=>"ticket", :name=>"priority", :operator=>"is", :value=>"#{TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]}"
                            },
                            {
                                :evaluate_on=>"ticket", :name=>"priority", :operator=>"is", :value=>"#{TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]}"
                            }
                        ]},
                        :label => "Priority is high or urgent"
                    },
                    {
                        :wf_node => 40001,
                        :data => {:target=>"ticket", :actions=> [{:name=>"send_to_pagerduty"}]},
                        :label => "Send to pagerduty"
                    },
                ]
            }
        ]
    }
  end

end
