# frozen_string_literal: true
def self.account
  Account.current
end

def self.current_user
  User.current
end

return if account.itil_changes.exists?

change = Itil::Change.seed(:account_id, :subject) do |s|
  s.account_id = account.id
  s.requester_id = current_user&.id
  s.subject = 'Getting ES3 back up to speed'
  s.status = Itil::ChangeConstants::OPEN
  s.priority = Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:low]
  s.impact = Itil::ChangeConstants::IMPACT_KEYS_BY_TOKEN[:low]
  s.risk = Itil::ChangeConstants::RISK_KEYS_BY_TOKEN[:low]
  s.change_type = Itil::ChangeConstants::TYPE_KEYS_BY_TOKEN[:minor]
  s.planned_start_date = 2.weeks.from_now - 1.second
  s.planned_end_date = 2.weeks.from_now
  s.workspace_id = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
end

Itil::ChangeBody.seed(:account_id, :change_id) do |s|
  s.change_id = change.id
  s.account_id = account.id
  s.description_html = "<div>Hi Team, <br/><br/> One of our email servers, Exchange Server (ES3) has been acting up.  We tried rebooting it, but that didn’t help. We need to get it replaced ASAP. <br/><br/>Regards<br/> #{change.requester.name}<br/> </div>"
end

Itil::ChangePlan.seed(:account_id, :change_id) do |s|
  s.change_id = change.id
  s.user_id = current_user&.id
  s.account_id = account.id
  s.description = 'Exchange Server 3 has gone down due to a CPU spike'
  s.description_html = '<div> 1.Backup existing information from the old server <br/> 2.Setup the new server with Windows Server 2008 <br/> 3.Install Exchange Server and configure it <br/> 4.Import data from the backup and get the server up and running.</div>'
end

Itil::ChangeReason.seed(:account_id, :change_id) do |s|
  s.change_id = change.id
  s.user_id = current_user&.id
  s.account_id = account.id
  s.description = 'Exchange Server 3 has gone down due to a CPU spike. Rebooting doesn’t solve the problem.'
  s.description_html = '<div> Exchange Server 3 has gone down due to a CPU spike. Rebooting doesn’t solve the problem. </div>'
end
