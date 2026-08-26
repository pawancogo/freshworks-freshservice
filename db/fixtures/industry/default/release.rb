  # frozen_string_literal: true
  def self.account
    Account.current
  end

  def self.current_user
    User.current
  end

  return if account.releases.exists?

  release = Itil::Release.seed(:account_id, :subject) do |s|
    s.account_id = account.id
    s.requester_id = current_user&.id
    s.subject = 'Replacing Exchange Server 3 (ES3)'
    s.status = Itil::ReleaseConstants::OPEN
    s.planned_start_date = 2.weeks.from_now - 1.second
    s.planned_end_date = 2.weeks.from_now
    s.priority = Itil::ReleaseConstants::PRIORITY_KEYS_BY_TOKEN[:low]
    s.release_type = Itil::ReleaseConstants::TYPE_KEYS_BY_TOKEN[:minor]
    s.workspace_id = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
  end

  Itil::ReleaseBody.seed(:account_id, :release_id) do |s|
    s.release_id = release.id
    s.account_id = account.id
    s.description_html = "<div>Hi Team,<br/><br/> Exchange Server 3 needs immediate replacement.  Please expedite this. <br/><br/> Regards <br/> #{release.requester.name}</div>"
  end
