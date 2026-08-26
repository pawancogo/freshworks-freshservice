# frozen_string_literal: true
module Integrations::Jira::JiraHelper
  def create_issue(jira_object, params)
    jira_object.create(params)
  end

  def update_issue(jira_object, params)
    jira_object.link_issue(params)
  end

  def unlink_issue(jira_object, params)
    jira_object.unlink_issue(params)
  end

  def destroy_jira_issue(jira_object, params)
    jira_object.delete(params)
  end

  def get_jira_projects_issues(jira_object)
    jira_object.fetch_jira_projects_issues
  end

  # Common app methods
  def load_app
    @installed_app ||= current_account.installed_app_data(:jira)
  end

  def jira_object
    @jira_obj = Integrations::JiraIssue.new(@installed_app)
  end

  def authenticated_agent_check
    render(status: :unauthorized) if current_user.blank? || current_user.agent.blank?
  end
end
