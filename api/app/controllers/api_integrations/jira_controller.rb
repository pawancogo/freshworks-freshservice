# frozen_string_literal: true
class ApiIntegrations::JiraController < ApiApplicationController
  include Integrations::Jira::JiraHelper
  before_action :jira_object, :authenticated_agent_check, except: [:notify]
  skip_before_action :build_object
  skip_before_action :load_object, except: [:destroy]

  def issues
    begin
      params[:body] = params['jira'].to_json
      res_data = create_issue(@jira_obj, params)
      render_response(res_data)
    rescue Exception => e
      Rails.logger.error "Error exporting ticket to jira issue. \n#{e.message}\n#{e.backtrace.join("\n\t")}"
      NewRelic::Agent.notice_error(e, {description: 'Error occoured in fetching project and issues'})
      render_response({exception: true, message: 'Error exporting ticket to jira issue', status: 400})
    end
  end

  def link
    begin
      res_data = update_issue(@jira_obj, params)
      render_response(res_data)
    rescue Exception => e
      Rails.logger.error "Error linking the ticket to the jira issue. \n#{e.message}\n#{e.backtrace.join("\n\t")}"
      NewRelic::Agent.notice_error(e, {description: 'Error linking the ticket to the jira issue'})
      render_response({exception: true, message: 'Error linking the ticket to the jira issue', status: 400})
    end
  end

  def unlink
    begin
      res_data = unlink_issue(@jira_obj, params)
      render_response(res_data)
    rescue Exception => e
      Rails.logger.error "Error unlinking the ticket from the jira issue. \n#{e.message}\n#{e.backtrace.join("\n\t")}"
      NewRelic::Agent.notice_error(e, {description: 'Error unlinking the ticket from the jira issue'})
      render_response({exception: true, message: 'Error unlinking the ticket from the jira issue', status: 400})
    end
  end

  def destroy
    begin
      params[:remote_integratable_id] = @item.remote_integratable_id
      res_data = destroy_jira_issue(@jira_obj, params)
      render_response(res_data)
    rescue Exception => e
      Rails.logger.error "Error deleting jira issue. \n#{e.message}\n#{e.backtrace.join("\n\t")}"
      NewRelic::Agent.notice_error(e, {description: 'Error unlinking the ticket from the jira issue'})
      render_response({exception: true, message: 'Error deleting jira issue', status: 400})
    end
  end

  def projects
    begin
      res_data = get_jira_projects_issues(@jira_obj)
      render_response(res_data)
    rescue Exception => e
      Rails.logger.error 'Error fetching the project and issues'
      NewRelic::Agent.notice_error(e, {description: 'Error occoured in fetching project and issues'})
      render_response({exception: true, message: 'Unable to fetch Projects and issues', status: 400})
    end

  end

  private

  def render_response(res_data)
    res_data[:status] = true if res_data[:status] == 1 || res_data[:status] == :success # Backward compatibility
    @json_response = res_data.to_json
    render '/json_response', status: (res_data[:exception] ? res_data[:status] : 200)
  end

  def scoper
    Integrations::IntegratedResource.where(installed_application_id: @installed_app.id)
  end

  def before_load_object
    load_app
  end
end
