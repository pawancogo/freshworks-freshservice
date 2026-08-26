# frozen_string_literal: true
def self.account
  Account.current
end

def self.current_user
  User.current
end

return if account.problems.exists?

problem = Itil::Problem.seed(:account_id, :subject) do |s|
  s.account_id = account.id
  s.requester_id = current_user&.id
  s.subject = 'Unable to reach email server'
  s.status = Itil::ProblemConstants::OPEN
  s.due_by = 2.weeks.from_now
  s.priority = Itil::ProblemConstants::PRIORITY_KEYS_BY_TOKEN[:low]
  s.impact = Itil::ProblemConstants::IMPACT_KEYS_BY_TOKEN[:low]
  s.workspace_id = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
end

Itil::ProblemBody.seed(:account_id, :problem_id) do |s|
  s.problem_id = problem.id
  s.account_id = account.id
  s.description_html = "<div>Hi guys, <br/><br/>We have been facing issues when we try to reach Email Server 3. Looks like there is something wrong here.<br/><br/>Regards<br/> #{problem.requester.name}<br/> </div> "
end

Itil::ProblemCause.seed(:account_id, :problem_id) do |s|
  s.problem_id = problem.id
  s.user_id = current_user&.id
  s.account_id = account.id
  s.description = 'Email server 3 has gone down due to a CPU spike'
  s.description_html = '<div>Email server 3 has gone down due to a CPU spike</div>'
end

Itil::ProblemImpact.seed(:account_id, :problem_id) do |s|
  s.problem_id = problem.id
  s.user_id = current_user&.id
  s.account_id = account.id
  s.description = 'All employees in the third floor have been affected. They will not be able to send or receive emails until the server is back up. '
  s.description_html = '<div> All employees in the third floor have been affected. They will not be able to send or receive emails until the server is back up.  </div>'
end
