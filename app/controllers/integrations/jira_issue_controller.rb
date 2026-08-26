require 'rubygems'

class Integrations::JiraIssueController < ApplicationController
  include Integrations::Constants
  include Integrations::AppsUtil
  include Redis::RedisKeys
  include Redis::IntegrationsRedis
  include Integrations::Jira::JiraHelper
  include Integrations::IntegrationHelper
  #extend Cache::Memcache::Itil::ItilStatus

  skip_before_action :check_privilege, :verify_authenticity_token, only: [:notify]
  before_action :load_app
  before_action :validate_request, only: [:notify] # TODO Needs to be replaced with OAuth authentication.
  before_action :jira_object, except: [:notify]
  before_action :authenticated_agent_check, except: [:notify]

  def create
    begin
      res_data = create_issue(@jira_obj, params)
      render :json => res_data
    rescue Exception => e
      Rails.logger.error "Error exporting ticket to jira issue. \n#{e.message}\n#{e.backtrace.join("\n\t")}"
      NewRelic::Agent.notice_error(e,{:description => "Error occoured in fetching project and issues"})
      render :json => {:errorMessages => ["Error exporting ticket to jira issue"]},:status => 404
    end
  end

  def update
    begin
      res_data = update_issue(@jira_obj, params)
      render :json => res_data
    rescue Exception => e
      Rails.logger.error "Error linking the ticket to the jira issue. \n#{e.message}\n#{e.backtrace.join("\n\t")}"
      NewRelic::Agent.notice_error(e,{:description => "Error linking the ticket to the jira issue"})
      render :json => {:errorMessages=> ["Error linking the ticket to the jira issue"]},:status => 404
    end
  end

  def unlink
    begin
      res_data = unlink_issue(@jira_obj, params)
      render :json => res_data
    rescue Exception => e
      Rails.logger.error "Error unlinking the ticket from the jira issue. \n#{e.message}\n#{e.backtrace.join("\n\t")}"
      NewRelic::Agent.notice_error(e,{:description => "Error unlinking the ticket from the jira issue"})
      render :json => {:errorMessages=> ["Error unlinking the ticket from the jira issue"]},:status => 404
    end
  end

  def destroy
    begin
      res_data = destroy_jira_issue(@jira_obj, params)
      render :json => res_data
    rescue Exception => e
      Rails.logger.error "Error deleting jira issue. \n#{e.message}\n#{e.backtrace.join("\n\t")}"
      NewRelic::Agent.notice_error(e,{:description => "Error unlinking the ticket from the jira issue"})
      render :json => {:errorMessages=> ["Error unlinking the ticket from the jira issue"]},:status => 404
    end
  end

  def fetch_jira_projects_issues
    begin
     render json: get_jira_projects_issues(@jira_obj)
    rescue Exception => e
     Rails.logger.error "Error fetching the project and issues"
     NewRelic::Agent.notice_error(e,{:description => "Error occoured in fetching project and issues"})
     render :json => {:errorMessages=> ["Unable to fetch Projects and issues"]},:status => 404
    end
  end

  def notify
    if params[:webhookEvent] == "remote_app_started"
      # TODO: Logic to fetch the jira public key and preserve it for later the oauth 2-legged signature verification.
    elsif @installed_app.present?
      # All webhooks from Jira are pushed to JiraWorker.
      SidekiqWorker::enqueue(Integrations::JiraWorker, {
        params: params,
        remote_integratable_id: @remote_integratable_id,
        selected_key: @selected_key,
        operation: 'notify'.freeze
      })
    end
    head :ok
  end

  def get_status
     params[:options]["password"] = nil if params[:options]["password"].empty?
     jira_status_json = @jira_obj.get_jira_status(params[:options]) 
     construct_status_field(jira_status_json)
     render json: { fields: @fields }
  end

  private

  def issue_changes
    @selected_key = params["changelog"].present? && params["changelog"]["items"].detect{ |changes| changes["field"] == "Key"}
  end

  def valid_auth_key?(auth_key)
    auth_key.try(:length) == 64 && auth_key == @installed_app.configs[:inputs]['auth_key']
  end

  def validate_app
    render_error('Jira App not installed'.freeze, 400) and return unless @installed_app
    render_error('Unauthorized Access'.freeze, 401) and return unless valid_auth_key?(params["auth_key"])
  end

  def validate_request
    validate_app
    return if performed?
    old_issue_id = issue_changes && @selected_key["fromString"]
    render_error('Bad Request'.freeze, 400) and return unless valid_request?(old_issue_id)
    @remote_integratable_id = old_issue_id || params["issue"]["key"]
    local_issues_with_integrated_resource = @installed_app.integrated_resources.where(remote_integratable_id: @remote_integratable_id)
    render_error('Mapped Freshservice entity not available'.freeze, 200) and return unless local_issues_with_integrated_resource.present?
    # currently many(FS) to one(Jira) integration is possible which is a bug. local_issues_with_integrated_resource.last have to be fixed during bug fix
    render_error(ErrorConstants::ERROR_MESSAGES[:cant_perform_action_on_archived_ticket], 403) and return if Account.current.ticket_archival? && archived_ticket?(local_issues_with_integrated_resource.last.local_integratable_id)
    return unless ignorable_event?(local_issues_with_integrated_resource, @remote_integratable_id)
    @installed_app = nil
    Rails.logger.info("Loopback JIRA request received with remote_integratable_id: #{@remote_integratable_id} for account_id: #{current_account.id}")
  end

  def valid_request?(old_issue_id)
    params["issue"] && (old_issue_id || params["issue"]["key"]) && !(params["changelog"] && params["changelog"]["items"] && params["changelog"]["items"][0]["field"] == "Attachment")
  end

  def ignorable_event?(local_issues_with_integrated_resource, remote_integratable_id)
    account_id = @installed_app.account_id
    is_redis_entry_removed = nil
    local_issues_with_integrated_resource.each do |local_issue|
      recently_updated_by_fd = get_integ_redis_key(jira_key(account_id, local_issue.local_integratable_id, remote_integratable_id))
      is_redis_entry_removed = remove_integ_redis_key(jira_key(account_id, local_issue.local_integratable_id, remote_integratable_id)) if recently_updated_by_fd
      break if is_redis_entry_removed == 1
    end
    is_redis_entry_removed == 1 || (params[:comment] && (params[:comment]["body"] =~ /Note added by .* in #{AppConfig["app_name"]}:/ || params[:comment]["body"] =~ /#{AppConfig["app_name"]} .* issue status changed to :/ || params[:comment]["body"] =~ /#{AppConfig["app_name"]} issue linked to Jira:/))
  end

  def jira_key(account_id, local_integratable_id, remote_integratable_id)
    INTEGRATIONS_JIRA_NOTIFICATION % {account_id: account_id, local_integratable_id: local_integratable_id, remote_integratable_id: remote_integratable_id}
  end

  def render_error(message, status_code)
    render body: message, status: status_code
  end

  def construct_status_field jira_status_json
   
    jira_status = {}
    @fields ={}
    ticket_status_hash = {:ticket_status => Helpdesk::TicketStatus.status_names_from_cache(current_account) }
    if current_account.features_included?(:itil_modules) 
      ticket_status_hash = ticket_status_hash[:ticket_status].inject({}) {|hash,(key,value)| hash[key] = value; hash}
      itil_statuses_hash_array = {:problem_status => Itil::Status.fetch_itil_statuses(current_account,'problem'), :change_status => Itil::Status.fetch_itil_statuses(current_account,'change'), :release_status => Itil::Status.fetch_itil_statuses(current_account,'release') }    
      itil_statuses_hash_array.inject({}) {|hash,(key,val)| @fields[key]=Hash[*val.map{|i| [i[1],i[0]]}.flatten]}
      @fields[:ticket_status] = ticket_status_hash
    else
      @fields[:ticket_status] = ticket_status_hash[:ticket_status].inject({}) {|hash,(key,value)| hash[key] = value; hash}
      @fields[:problem_status] = {}
      @fields[:change_status] = {}
      @fields[:release_status] = {}
    end
    jira_status_json.each {|status|  jira_status[status["name"]] = status["name"] }
    @fields.merge!({:jira_status => jira_status})
  end
end
