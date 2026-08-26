# frozen_string_literal: true

module FreshreleaseConfig
  include Freshrelease::FreshreleaseUtil

  INTEGRATABLE_TYPE_MAP = TicketConstants::ESM_TICKET_TYPES_BY_NAME.map { |type_name, _id| { type_name => 'Helpdesk::Ticket' } }.inject(:merge).merge!({
    'Problem' => 'Itil::Problem',
    'Change' => 'Itil::Change',
    'Release' => 'Itil::Release',
    'Asset' => 'Cmdb::ConfigItem',
    'Helpdesk::Ticket' => 'Helpdesk::Ticket'
  }).freeze

  FRESHRELEASE_FILTER_CONSTANTS = {
    current_user: -1
  }.freeze

  FRESHRELEASE_SYSTEM_USER = { email: 'system-no-reply@freshrelease.com' }
  CIRCUIT_BOX_ERRORS = [Circuitbox::ServiceFailureError, Circuitbox::OpenCircuitError].freeze

  API_URL = FRESHRELEASE_CONFIG[:api_url]
  API_URL_V2 = FRESHRELEASE_CONFIG[:api_url_v2]
  API_SECRET = FRESHRELEASE_CONFIG[:api_secret]
  BASE_DOMAIN = FRESHRELEASE_CONFIG[:base_domain]
  BASE_DOMAIN_V2 = FRESHRELEASE_CONFIG[:base_domain_v2]
  GLOBAL_TIMEOUT = 10

  INTEGRATED_RESOURCE_TYPES = {
    'Service Request': 'tickets',
    'Incident': 'tickets',
    'Ticket': 'tickets',
    'Case': 'tickets',
    'Query': 'tickets',
    'Issue': 'tickets',
    'Request': 'tickets',
    'Change': 'itil_changes',
    'Problem': 'problems',
    'Asset': 'config_items',
    'Helpdesk::Ticket': 'tickets',
    'Major Incident': 'tickets'
  }.freeze

  FRESHRELEASE_REST_API = {
    link_account: {
      method: "post",
      rest_url: "fw_api/accounts/link",
      content_type: "application/json"
    },
    signup_account: {
      method: "post",
      rest_url: "fw_api/accounts",
      content_type: "application/json"
    },
    unlink_account: {
      method: "delete",
      rest_url: "fw_api/accounts/unlink",
      content_type: "application/json"
    },
    fetch_project: {
      method: "get",
      rest_url: "fw_api/projects/%{id}",
      content_type: "application/json"
    },
    fetch_projects: {
      method: "get",
      rest_url: "fw_api/projects?include=owner",
      content_type: "application/json"
    },
    fetch_issue_types: {
      method: "get",
      rest_url: "%{projectId}/fw_api/issue_types",
      content_type: "application/json"
    },
    add_agents: {
      method: "post",
      rest_url: "fw_api/users/add_users",
      content_type: "application/json"
    },
    suggest_assignees: {
      method: "get",
      rest_url: "%{projectId}/fw_api/users/suggest?q=%{query}",
      content_type: "application/json"
    },
    fetch_issues: {
      method: "get",
      rest_url: "%{projectId}/fw_api/issues",
      content_type: "application/json"
    },
    create_issue: {
      method: "post",
      rest_url: "%{projectId}/fw_api/issues",
      content_type: "application/json"
    },
    # this api is used to seach all issues for a particular project from freshrelease
    suggest_issues: {
      method: "get",
      rest_url: "%{projectId}/fw_api/issues/suggest?q=%{query}&page=%{page}&limit=%{limit}",
      content_type: "application/json"
    },
    unlink_issue: {
      method: "post",
      rest_url: "%{projectId}/fw_api/issues/unlink?remote_resource_id=%{resourceId}&remote_resource_type=%{resourceType}",
      content_type: "application/json"
    },
    link_issue: {
      method: "post",
      rest_url: "%{projectId}/fw_api/issues?remote_resource_id=%{resourceId}&remote_resource_type=%{resourceType}",
      content_type: "application/json"
    },
    linked_issues: {
      method: "get",
      rest_url: "fw_api/issues?remote_resource_id=%{resourceId}&remote_resource_type=%{resourceType}",
      content_type: "application/json"
    },
    fetch_issue: {
      method: "get",
      rest_url: "%{projectId}/fw_api/issues/%{issueId}",
      content_type: "application/json"
    },
    create_fr_project: {
      method: "post",
      rest_url: "fw_api/projects",
      content_type: "application/json"
    },
    link_fr_project: {
      method: "post",
      rest_url: "fw_api/projects",
      content_type: "application/json"
    },
    unlink_fr_project: {
      method: "post",
      rest_url: "fw_api/projects/unlink",
      content_type: "application/json"
    },
    fetch_linked_fr_projects: {
      method: "get",
      rest_url: "fw_api/projects?include=owner&remote_resource_id=%{resourceId}&remote_resource_type=%{resourceType}",
      content_type: "application/json"
    },
    fetch_issue_priorities: {
      method: "get",
      rest_url: "%{projectId}/fw_api/priorities",
      content_type: "application/json"
    },
    remove_agents: {
      method: "delete",
      rest_url: "fw_api/users/remove_users",
      content_type: "application/json"
    },
    domain_changed: {
      method: "post",
      rest_url: "fw_api/accounts/event_callback",
      content_type: "application/json"
    },
    filter_issues: {
      method: "get",
      rest_url: "fw_api/issues",
      content_type: "application/json"
    },
    fr_assignment_metrics: {
      method: "get",
      rest_url: "fw_api/users/%{userId}/assignment_metrics",
      content_type: "application/json"
    },
    get_user_id: {
      method: "get",
      rest_url: "fw_api/users?email=%{email}",
      content_type: "application/json"
    },
    suggest_projects: {
      method: "get",
      rest_url: "fw_api/projects/suggest?q=%{query}",
      content_type: "application/json"
    },
    # this api is used to seach all issues across all projects from freshrelease
    suggest_all_issues: {
      method: "get",
      rest_url: "fw_api/issues/search?q=%{query}",
      content_type: "application/json"
    },
    # this api endpoint supports search, sorting and filters on fr projects
    filter_projects: {
      method: "get",
      rest_url: "fw_api/projects?q=%{query}",
      content_type: "application/json"
    },
    project_placeholders: {
      method: "get",
      rest_url: "fw_api/projects/placeholders",
      content_type: "application/json"
    },
    project_task_placeholders: {
      method: "get",
      rest_url: "fw_api/issues/placeholders",
      content_type: "application/json"
    },
    reports_session: {
      method: 'post',
      rest_url: 'fw_api/reports/session_token',
      content_type: "application/json"
    },
    quick_close: {
      method: 'put',
      rest_url: '%{projectKey}/fw_api/issues/%{issueKey}/toggle_status'
    },
    project_memberships: {
      method: 'get',
      rest_url: 'fw_api/users/project_memberships'
    },
    slack_event_callbacks: {
      method: 'post',
      rest_url: 'fw_api/accounts/event_callback',
      content_type: "application/json"
    },
    migrate_fs_pm_data: {
        method: 'post',
        rest_url: 'fw_api/accounts/migrate',
        content_type: "application/json"
    },
    fr_details: {
      method: 'get',
      rest_url: 'fw_api/accounts/fr_details',
      content_type: "application/json"
    },
    enable_erm: {
      method: 'put',
      rest_url: 'fw_api/erm/enable',
      content_type: "application/json"
    },
    disable_erm: {
      method: 'put',
      rest_url: 'fw_api/erm/disable',
      content_type: "application/json"
    },
    suggest_my_projects: {
      method: 'get',
      rest_url: 'fw_api/projects/suggest?q=%{query}&bucket=my_unresolved',
      content_type: 'application/json'
    }
  }

  FRESHRELEASE_URL_CHANGE_ACTION_DETAILS_KEYS = {
      domain_changed: {
          new_url_key: 'new_domain',
          old_url_key: 'old_domain',
      },
      cname_changed: {
          new_url_key: 'new_cname',
          old_url_key: 'old_cname',
      }
  }

  FRESHRELEASE_APIS = %i[suggest_priorities suggest_statuses update_issue list_project_templates suggest_reporters assign_multiple]

  def create_rest_url(action, params)
    rest_url = FRESHRELEASE_REST_API[action][:rest_url] % params[:placeholder]&.symbolize_keys
    if params[:query_params].present?
      query_string = CGI.unescape(Rack::Utils.build_nested_query(params[:query_params]))
      seperator = (params[:placeholder].present? && (rest_url.include? '?')) ? "&" : "?"
      rest_url = "#{rest_url}#{seperator}#{query_string}"
    end
    rest_url
  end

  def make_api(action, domain, params, payload)
    params["setting"]&.delete("activity_data")
    # exclude_user_scope can sent specifically in params to remove user scope
    payload.delete(:user_email) if params["exclude_user_scope"].to_s.eql?("true")
    default_domain = API_URL
    base_domain = BASE_DOMAIN
    product = (params.dig('product') == 'freshservice_bundle' || params.dig("setting", "bundle_id") || fs_current_account.freshid_bundle_id ) ? 'freshservice_bundle' : 'freshservice_native'
    Rails.logger.info("Product type ::: #{product}") # TODO remove after testing
    begin
      params = params.to_h.with_indifferent_access if params.respond_to?(:to_h)
      host = domain || default_domain
      protocol = Rails.env.development? ? "http://" : "https://"
      host = host.include?("http") ? host : "#{protocol}#{host}"
      # we are certain that period ('.') character will only be present in the domain here. there won't be any route or query string after domain.
      host = host.split('.').reverse[2..-1].reverse.join('.')
      response_hash = nil
      if BaseRedis.get_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER) == '-1'
        auth = {
          rest_url: create_rest_url(action, params),
          domain: "#{host}.#{base_domain}",
          method: FRESHRELEASE_REST_API[action][:method],
          custom_auth_header: {
            Authorization: "#{product} token=#{generate_jwt_token(payload)}"
          },
          custom_headers_data: {
            "X-FRONTEND-APP": 'true'
          },
          content_type: "application/json",
          follow_redirects: false
          }
        auth.merge!({body: params["setting"].to_json}) if params["setting"].present?
        response = HttpRequestProxy.new.fetch(auth, "")
        response_hash = process_response(response, params)
      else
        headers = {
          Authorization: "#{product} token=#{generate_jwt_token(payload)}",
          'Content-Type': 'application/json',
          "X-FRONTEND-APP": true
        }
        body = params["setting"].to_json if params["setting"].present?
        response = ServiceHelpers::FreshreleaseServiceClient.new(headers, body, FRESHRELEASE_REST_API[action][:method],  "#{host}.#{base_domain}/#{create_rest_url(action, params)}", :freshrelease, { max_redirects: 0 }).make_request
        response_hash = process_service_client_response(response, params)
      end
      return response_hash
      # return {:body => response_body, :status => response[:status]}
    rescue => e
      if CIRCUIT_BOX_ERRORS.include?(e.class)
        # returning 408 for open circuit errors, time out and service unavailable error
        return { status: 408, message: 'Unable to connect to the server' }
      end
      NewRelic::Agent.notice_error(e)
    end
  end

  def dispatch_url_change(api, event, new_url, old_url, action = 'api_call')
    SidekiqWorker.enqueue(
        FreshreleaseWorker,
        {
            account_id: fs_current_account.id,
            action: action,
            api: api.to_sym,
            params: {
                'event' => event,
                'details' => { FRESHRELEASE_URL_CHANGE_ACTION_DETAILS_KEYS[event.to_sym][:new_url_key] => new_url,
                               FRESHRELEASE_URL_CHANGE_ACTION_DETAILS_KEYS[event.to_sym][:old_url_key] => old_url }
            }
        }) if freshrelease_enabled? && FRESHRELEASE_REST_API[api.to_sym].present? && ( new_url != old_url )
  end

  def fs_current_account
    Account.current
  end

  def freshrelease_app_data
    @app_data ||= fs_current_account.installed_app_data('freshrelease')
  end

  # freshrelease_domain should only be called after verifying the presence of freshrelease integration
  def freshrelease_domain
    freshrelease_app_data.configs[:inputs][:domain]
  end

  def freshrelease_enabled?
    !freshrelease_app_data.blank?
  end

  def generate_jwt_token(signature)
    jwt = JWT.encode(signature, API_SECRET)
    JWE.encrypt(jwt, API_SECRET, alg: 'dir')
  end

  def add_fr_resource(response_data, request_data, type = "issue")
    remote_data = {
        integrated_resource: {
            remote_integratable_id: response_data[type]["key"],
            installed_application_id: @installed_app.id,
            account: Account.current,
            local_integratable_id: request_data["remote_resource_id"],
            local_integratable_type: request_data["remote_resource_type"],
            config_data: {}
        },
        'application_id' => @installed_app.application.id
    }
    Integrations::IntegratedResource.createResource(remote_data)

    # Push the association activity to central
    log_activity(INTEGRATABLE_TYPE_MAP[request_data["remote_resource_type"]], request_data["remote_resource_id"], type, "attached")
  end

  # trigger_fr_call method is used in workflow automator

  # rubocop:disable Style/RedundantSelf
  def trigger_fr_call(action, params, issue_type, act_on_type)
    params['setting'] = params.stringify_keys
    domain = @installed_app.configs[:inputs][:domain]

    payload = { user_email: FRESHRELEASE_SYSTEM_USER[:email] }

    response_data = make_api(action, domain, params, payload)
    additional_data = {}
    additional_data[:act_on_type] = act_on_type

    if response_data[:status] == 200
      fr_name = response_data.dig(:body, issue_type, 'name')
      fr_key = response_data.dig(:body, issue_type, 'key')

      # issue key is of the form <project-key>-<id> eg. PRJ-1, PRJ-42

      # Freshrelease project and issue url are of the following form
      # project - https://<fr-domain>/<project-key> eg. https://sample-org.freshrelease.com/PRJ
      # issue - https://<fr-domain>/<project-key>/issues/<issue-key> eg. https://sample-org.freshrelease.com/PRJ/issues/PRJ-12

      url = "#{fr_entity_base_url}#{fr_key.split('-')[0]}"
      url = "#{url}/tasks/#{fr_key}" if issue_type.eql?('issue')

      additional_data[:url] = url
      additional_data[:name] = fr_name

      add_fr_resource(response_data[:body], params['setting'], issue_type)
      operation_response = "fr_#{issue_type}_added"
    elsif response_data[:error].present?
      # Freshrelease sends errors as an array of hashes of the form [{{"field"=>"base", "message"=>" not found", "error_code"=>400}}]
      error_info = response_data[:error].first
      operation_response = "fr_#{issue_type}_generic_error" # generic error message
      if issue_type.eql?('project')
        additional_data[:name] = params.dig('setting', 'project', :name)
        operation_response = "fr_project_name_error" if error_info['message'].eql?('Project name is already taken.')
        operation_response = "fr_project_template_not_found" if error_info['message'].eql?('Project template not found')
      end
    end

    self.external_attr[:rule].set_action_change(operation_response.to_sym, additional_data) if self.external_attr[:rule]
  end

  def install_freshrelease(response_data, request_data)
    account_creating_agent_data = [{
                                       'id' => @current_user.agent.id, # account creator will always be an agent
                                       'email' => @current_user.email,
                                       'name' => @current_user.name
                                   }]
    config_hash = {
        domain: response_data['freshrelease_account_domain'] || request_data['subdomain'],
        agents: account_creating_agent_data,
        projects: [],
        fr_account_id: response_data['freshrelease_account_id']
    }
    Integrations::Application.install_or_update(Integrations::Constants::HIDDEN_APPS[:freshrelease], @current_account.id, config_hash)
    # Notify freshrelease if slack is installed
    SidekiqWorker.enqueue(ServiceBot::SlackNotifyFreshreleaseWorker, {single_access_token: @current_user.single_access_token, event: event_name }) if service_bot_slack_on_bundled_account?
  end
  # rubocop:enable Style/RedundantSelf

  private

    def service_bot_slack_on_bundled_account?
      @current_account.features_included?(:fr_project)
    end

    def event_name
      @current_account.installed_app_data(:service_bot_slack) ? "collab_app_installed" : "collab_app_uninstalled"
    end

    def process_response(response, params = nil)
      response_body = (response[:text] != "null") ? JSON.parse(response[:text]) : {}
      response_data = {status: response[:status]}
      if response_body["errors"]
        response_data.merge!({error: response_body["errors"]})
      else
        return response_body if params.present? && params[:wlm].present?
        response_data.merge!({body: response_body})
      end
    end

    def process_service_client_response(response, params = nil)
      response_body = (response.body != "null") ? JSON.parse(response.body) : {}
      response_data = { status: response.code }
      if response_body["errors"]
        response_data.merge!({error: response_body["errors"]})
      else
        return response_body if params.present? && params[:wlm].present?
        response_data.merge!({body: response_body})
      end
    end
end
