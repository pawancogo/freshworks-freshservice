# frozen_string_literal: true

def self.account
  Account.current
end

def self.workspace_id
  Current.workspace_creation_seeding[:workspace_id]
end

template_type = Current.workspace_creation_seeding[:template_type]

def self.seed_hr_ws_data(user)
end

def self.seed_it_ws_data(user)
  release = Itil::Release.seed(:account_id, :workspace_id, :subject) do |s|
    s.account_id = account.id
    s.requester_id = user.id
    s.subject = 'Replacing Exchange Server 3 (ES3)'
    s.status = Itil::ReleaseConstants::OPEN
    s.planned_start_date = 2.weeks.from_now - 1.second
    s.planned_end_date = 2.weeks.from_now
    s.priority = Itil::ReleaseConstants::PRIORITY_KEYS_BY_TOKEN[:low]
    s.release_type = Itil::ReleaseConstants::TYPE_KEYS_BY_TOKEN[:minor]
    s.workspace_id = workspace_id
  end

  Itil::ReleaseBody.seed(:account_id, :release_id) do |s|
    s.release_id = release.id
    s.account_id = account.id
    s.description_html = "<div>Hi Team,<br/><br/> Exchange Server 3 needs immediate replacement.  Please expedite this. <br/><br/> Regards <br/> #{release.requester.name}</div>"
  end
  ActsAsTenant.current_tenant = account
  change = Itil::Change.seed(:account_id, :workspace_id, :subject) do |s|
    s.account_id = account.id
    s.requester_id = user.id
    s.subject = 'Getting ES3 back up to speed'
    s.status = Itil::ChangeConstants::OPEN
    s.priority = Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:low]
    s.impact = Itil::ChangeConstants::IMPACT_KEYS_BY_TOKEN[:low]
    s.risk = Itil::ChangeConstants::RISK_KEYS_BY_TOKEN[:low]
    s.change_type = Itil::ChangeConstants::TYPE_KEYS_BY_TOKEN[:minor]
    s.release_id = release.id
    s.planned_start_date = 2.weeks.from_now - 1.second
    s.planned_end_date = 2.weeks.from_now
    s.workspace_id = workspace_id
  end

  Itil::ChangeBody.seed(:account_id, :change_id) do |s|
    s.change_id = change.id
    s.account_id = account.id
    s.description_html = "<div>Hi Team, <br/><br/> One of our email servers, Exchange Server (ES3) has been acting up.  We tried rebooting it, but that didn’t help. We need to get it replaced ASAP. <br/><br/>Regards<br/> #{change.requester.name}<br/> </div>"
  end

  Itil::ChangePlan.seed(:account_id, :change_id) do |s|
    s.change_id = change.id
    s.user_id = user.id
    s.account_id = account.id
    s.description = 'Exchange Server 3 has gone down due to a CPU spike'
    s.description_html = '<div> 1.Backup existing information from the old server <br/> 2.Setup the new server with Windows Server 2008 <br/> 3.Install Exchange Server and configure it <br/> 4.Import data from the backup and get the server up and running.</div>'
  end

  Itil::ChangeReason.seed(:account_id, :change_id) do |s|
    s.change_id = change.id
    s.user_id = user.id
    s.account_id = account.id
    s.description = 'Exchange Server 3 has gone down due to a CPU spike. Rebooting doesn’t solve the problem.'
    s.description_html = '<div> Exchange Server 3 has gone down due to a CPU spike. Rebooting doesn’t solve the problem. </div>'
  end

  problem = Itil::Problem.seed(:account_id, :workspace_id, :subject) do |s|
    s.account_id = account.id
    s.requester_id = user.id
    s.subject = 'Unable to reach email server'
    s.status = Itil::ProblemConstants::OPEN
    s.due_by = 2.weeks.from_now
    s.priority = Itil::ProblemConstants::PRIORITY_KEYS_BY_TOKEN[:low]
    s.impact = Itil::ProblemConstants::IMPACT_KEYS_BY_TOKEN[:low]
    s.change_id = change.id
    s.workspace_id = workspace_id
  end

  Itil::ProblemBody.seed(:account_id, :problem_id) do |s|
    s.problem_id = problem.id
    s.account_id = account.id
    s.description_html = "<div>Hi guys, <br/><br/>We have been facing issues when we try to reach Email Server 3. Looks like there is something wrong here.<br/><br/>Regards<br/> #{problem.requester.name}<br/> </div> "
  end

  Itil::ProblemCause.seed(:account_id, :problem_id) do |s|
    s.problem_id = problem.id
    s.user_id = user.id
    s.account_id = account.id
    s.description = 'Email server 3 has gone down due to a CPU spike'
    s.description_html = '<div>Email server 3 has gone down due to a CPU spike</div>'
  end

  Itil::ProblemImpact.seed(:account_id, :problem_id) do |s|
    s.problem_id = problem.id
    s.user_id = user.id
    s.account_id = account.id
    s.description = 'All employees in the third floor have been affected. They will not be able to send or receive emails until the server is back up. '
    s.description_html = '<div> All employees in the third floor have been affected. They will not be able to send or receive emails until the server is back up.  </div>'
  end

  if problem.itil_tasks.blank?
    task_params = {user_id: user.id, account_id: account.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], title: 'Please troubleshoot Email server (ES3)', description: "Hi,\n\nPlease troubleshoot Email server (ES3)\n\nRegards\n#{problem.requester.name}\n"}
    Task::TaskActionService.call(task_params: task_params, parent_obj: problem, action: :create)
  end

  ticket = account.tickets.first
  ticket.itil_ticket.update(problem_id: problem.id, change_id: change.id)

  mod_mapping = ticket.changes_mapping.build
  mod_mapping.write_attribute(:secondary_item_id, change.id)
  mod_mapping.save

  mod_mapping = ticket.problems_mapping.build
  mod_mapping.write_attribute(:secondary_item_id, problem.id)
  mod_mapping.save

  mod_mapping = change.problems_mapping.build
  mod_mapping.write_attribute(:secondary_item_id, problem.id)
  mod_mapping.save

  # task = account.itil_tasks.first
  # task.taskable_display_id = problem.display_id
  # task.save
end

def self.seed_facilities_ws_data(user)
end

def self.seed_legal_ws_data(user)
end

def self.seed_finance_ws_data(user)
end

def self.seed_all_purpose_ws_data(user)
end
unless Workspace.current.try(:cloned_workspace?)
begin
  user = account.all_users.find_by(email: 'jack@freshservice.com')
  unless user
    create_params = {
      name: 'Jack',
      email: 'jack@freshservice.com',
      deleted: true,
      helpdesk_agent: true,
      user_roles_attributes: [
        {role_id: account.roles.agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'], group_id: nil}
      ]
    }
    user = UserCreateService.new({user_params: create_params}).call
  end
  self.send("seed_#{template_type}_ws_data", user)
rescue => e
  Rails.logger.tagged("ESM-FIXTURE") { Rails.logger.info("#{e}\nMessage - #{e.message}\nBacktrace -\n#{e.backtrace.join("\n")}, acc: #{Account.current.id}") }
end
end
