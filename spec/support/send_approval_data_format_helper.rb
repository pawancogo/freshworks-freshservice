# frozen_string_literal: false

module SendApprovalDataFormatHelper
=begin
  Send approval email data format case for task -> parent change only one cab member
=end
  def approval_cab_task_change_one_agent(cab_id, agent)
    {
      name: 'send_approval_mail',
      value: cab_id,
      cab_data: cab_id,
      cab_agents: agent,
      approval_type: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:everyone]
    }
  end

=begin
  Send approval email data format case for task -> parent change with multiple cab members
=end

  def approval_cab_task_change(cab_id, agents)
    {
      name: 'send_approval_mail',
      value: cab_id,
      cab_data: cab_id,
      cab_agents: agents,
      approval_type: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:everyone]
    }
  end

  def approval_task_change_user(agent)
    {
      name: 'send_approval_mail',
      value: agent,
      approval_type: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:everyone]
    }
  end

  def approval_task_change_multiple_user(agents)
    {
      name: 'send_approval_mail',
      value: agents,
      approval_type: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:everyone]
    }
  end
end
