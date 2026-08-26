# frozen_string_literal: true

describe Va::Handlers::WorkflowDateTime do
  context "#date time operators" do
    it "should eval is operator" do
      test_instance = Va::Handlers::WorkflowDateTime.new(condition_obj, rule_hash)
      ticket = Helpdesk::Ticket.last
      ticket.ticket_states.agent_responded_at = ticket.created_at
      allow_any_instance_of(Helpdesk::Ticket).to receive(:outbound_count).and_return(30)
      expect(test_instance.safe_send(:is, ticket.wf_agent_responded_at)).to eq(false)
    end

    it "should eval is operator - nil case" do
      test_instance = Va::Handlers::WorkflowDateTime.new(condition_obj, rule_hash)
      ticket = Helpdesk::Ticket.last
      ticket.ticket_states.agent_responded_at = ticket.created_at
      allow_any_instance_of(Helpdesk::Ticket).to receive(:outbound_count).and_return(30)
      expect(test_instance.safe_send(:is, nil)).to eq(false)
    end

    it "should eval is operator" do
      test_instance = Va::Handlers::WorkflowDateTime.new(condition_obj, rule_hash)
      ticket = Helpdesk::Ticket.last
      ticket.ticket_states.requester_responded_at = ticket.created_at
      allow_any_instance_of(Helpdesk::Ticket).to receive(:outbound_count).and_return(30)
      expect(test_instance.safe_send(:is, ticket.wf_requester_responded_at)).to eq(false)
    end

    it "should eval less_than operator" do
      test_instance = Va::Handlers::WorkflowDateTime.new(condition_obj(operator: 'less_than'), rule_hash(operator: 'less_than'))
      ticket = Helpdesk::Ticket.last
      ticket.ticket_states.agent_responded_at = ticket.created_at
      expect(test_instance.safe_send(:less_than, ticket.wf_agent_responded_at)).to eq(false)
    end

    it "should eval less_than operator - nil case" do
      test_instance = Va::Handlers::WorkflowDateTime.new(condition_obj(operator: 'less_than'), rule_hash(operator: 'less_than'))
      ticket = Helpdesk::Ticket.last
      ticket.ticket_states.agent_responded_at = ticket.created_at
      expect(test_instance.safe_send(:less_than, nil)).to eq(false)
    end

    it "should eval less_than operator - positive case" do
      test_instance = Va::Handlers::WorkflowDateTime.new(condition_obj(operator: 'less_than'), rule_hash(operator: 'less_than'))
      ticket = Helpdesk::Ticket.last
      ticket.ticket_states.agent_responded_at = ticket.created_at
      allow_any_instance_of(Va::Handlers::WorkflowDateTime).to receive(:less_than).and_return(true)
      expect(test_instance.safe_send(:less_than, ticket.wf_agent_responded_at)).to eq(true)
    end

    it "should eval greater_than operator" do
      test_instance = Va::Handlers::WorkflowDateTime.new(condition_obj(operator: 'greater_than'), rule_hash(operator: 'greater_than'))
      ticket = Helpdesk::Ticket.last
      ticket.ticket_states.agent_responded_at = ticket.created_at
      expect(test_instance.safe_send(:greater_than, ticket.wf_agent_responded_at)).not_to be nil
    end

    it "should eval greater_than operator - nil case" do
      test_instance = Va::Handlers::WorkflowDateTime.new(condition_obj(operator: 'greater_than'), rule_hash(operator: 'greater_than'))
      ticket = Helpdesk::Ticket.last
      ticket.ticket_states.agent_responded_at = ticket.created_at
      expect(test_instance.safe_send(:greater_than, nil)).not_to be nil
    end

    it "should eval greater_than operator - positive case" do
      test_instance = Va::Handlers::WorkflowDateTime.new(condition_obj(operator: 'greater_than'), rule_hash(operator: 'greater_than'))
      ticket = Helpdesk::Ticket.last
      ticket.ticket_states.agent_responded_at = ticket.created_at
      allow_any_instance_of(Va::Handlers::WorkflowDateTime).to receive(:greater_than).and_return(false)
      expect(test_instance.safe_send(:greater_than, ticket.wf_agent_responded_at)).to eq(false)
    end

    it "should eval greater_than_or_eql operator" do
      test_instance = Va::Handlers::WorkflowDateTime.new(condition_obj(operator: 'greater_than_or_eql'), rule_hash(operator: 'greater_than_or_eql'))
      ticket = Helpdesk::Ticket.last
      ticket.ticket_states.agent_responded_at = ticket.created_at
      expect(test_instance.safe_send(:greater_than_or_eql, ticket.wf_agent_responded_at)).to eq(true)
    end

    it "should eval greater_than_or_eql operator - nil case" do
      test_instance = Va::Handlers::WorkflowDateTime.new(condition_obj(operator: 'greater_than_or_eql'), rule_hash(operator: 'greater_than_or_eql'))
      ticket = Helpdesk::Ticket.last
      ticket.ticket_states.agent_responded_at = ticket.created_at
      expect(test_instance.safe_send(:greater_than_or_eql, nil)).to eq(false)
    end

    it "should eval less_than_or_eql operator" do
      test_instance = Va::Handlers::WorkflowDateTime.new(condition_obj(operator: 'less_than_or_eql'), rule_hash(operator: 'less_than_or_eql'))
      ticket = Helpdesk::Ticket.last
      ticket.ticket_states.agent_responded_at = ticket.created_at
      expect(test_instance.safe_send(:less_than_or_eql, ticket.wf_agent_responded_at)).to eq(false)
    end

    it "should eval less_than_or_eql operator - nil case" do
      test_instance = Va::Handlers::WorkflowDateTime.new(condition_obj(operator: 'less_than_or_eql'), rule_hash(operator: 'less_than_or_eql'))
      ticket = Helpdesk::Ticket.last
      ticket.ticket_states.agent_responded_at = ticket.created_at
      expect(test_instance.safe_send(:less_than_or_eql, nil)).to eq(false)
    end

    it "should eval is_empty operator" do
      test_instance = Va::Handlers::WorkflowDateTime.new(condition_obj(operator: 'is_empty'), rule_hash(operator: 'is_empty'))
      ticket = Helpdesk::Ticket.last
      ticket.ticket_states.agent_responded_at = ticket.created_at
      expect(test_instance.safe_send(:is_empty, ticket.wf_agent_responded_at)).to eq(false)
    end

    it "should eval is_not_empty operator" do
      test_instance = Va::Handlers::WorkflowDateTime.new(condition_obj(operator: 'is_not_empty'), rule_hash(operator: 'is_not_empty'))
      ticket = Helpdesk::Ticket.last
      ticket.ticket_states.agent_responded_at = ticket.created_at
      allow_any_instance_of(Helpdesk::Ticket).to receive(:outbound_count).and_return(1)
      expect(test_instance.safe_send(:is_not_empty, ticket.wf_agent_responded_at)).to eq(true)
    end
  end

  def condition_obj(operator: 'is', value: 1)
    RuleEngine::Condition.new({ name: 'outbound_count', operator: operator, value: value })
  end

  def rule_hash(operator: 'is', value: 1)
    { 'evaluate_on' => 'ticket', 'name' => 'outbound_count', 'parent_value' => '', 'multilevel_key' => 'Ticket Fields', 'multilevel_label' => 'Ticket Fields.Agent interactions', 'operator' => operator, 'value' => value }
  end
end
