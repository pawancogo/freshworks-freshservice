class Integrations::JiraWorker < BaseWorker
	include Integrations::Jira::Helper
	sidekiq_options queue: :jira_Worker
	JIRA_TIMEOUT = 180

	# rubocop:disable PerceivedComplexity
	# rubocop:disable CyclomaticComplexity
	def perform(options = {})
		current_account = Account.current
		installed_app = current_account.installed_app_data(Integrations::Constants::APP_NAMES[:jira])
		return unless installed_app
		operation = options[:operation]
		unless operation == 'notify'.freeze # Below logic not required for notify of jira wevhook calls
			password = installed_app.configsdecrypt_password
			options[:password] = password
			if options[:local_integratable_type]
				case options[:local_integratable_type]
				when 'issue-tracking-ticket'
					local_issue_obj = Account.current.tickets.find(options[:local_integratable_id])
				when 'issue-tracking-problem'
					local_issue_obj = Account.current.problems.find(options[:local_integratable_id])
				when 'issue-tracking-change'
					local_issue_obj = Account.current.itil_changes.find(options[:local_integratable_id])
				when 'issue-tracking-release'
					local_issue_obj = Account.current.releases.find(options[:local_integratable_id])
				else
				end
			end
		end

        begin
			if(operation == 'notify'.freeze)
				jira_webhook = Integrations::JiraWebhook.new(options[:params])
				jira_webhook.update_local(installed_app, options[:remote_integratable_id], options[:selected_key])
			elsif(operation == 'update'.freeze)
				jira_issue = Integrations::JiraIssue.new(installed_app)
				Timeout.timeout(JIRA_TIMEOUT) {
					options[:local_obj] = local_issue_obj
					# Updating description in worker 'cos attachments might be big.
					jira_issue.update_desc(options, local_issue_obj) unless exclude_attachment?(installed_app)
					jira_issue.update(options, false)
					jira_issue.construct_attachment_params(options[:integrated_resource]["remote_integratable_id"], local_issue_obj ) unless exclude_attachment?(installed_app)
					jira_issue.push_existing_notes_to_jira(options[:integrated_resource]["remote_integratable_id"], local_issue_obj) if allow_notes?(installed_app)
				}
			elsif(operation == "link_issue")
				jiraIssue = Integrations::JiraIssue.new(installed_app)
				Timeout.timeout(JIRA_TIMEOUT) {
					jiraIssue.construct_attachment_params(options[:integrated_resource]["remote_integratable_id"],local_issue_obj ) unless exclude_attachment?(installed_app)
					jiraIssue.push_existing_notes_to_jira(options[:integrated_resource]["remote_integratable_id"], local_issue_obj) if allow_notes?(installed_app)
				}
			else
				jira_webhook = Integrations::JiraWebhook.new(installed_app,HttpRequestProxy.new,options)
				Timeout.timeout(JIRA_TIMEOUT) {
					jira_webhook.send(operation)
				}
			end
		rescue Timeout::Error => timeouterr
        	Rails.logger.debug "Timeout error on jira updates - #{timeouterr}"
        	NewRelic::Agent.notice_error(timeouterr)
			rescue Exception => error
			Rails.logger.debug "Jira rescue updates Failed - #{error}"
			NewRelic::Agent.notice_error(error)
		end
	end
  # rubocop:enable PerceivedComplexity
  # rubocop:enable CyclomaticComplexity
end
