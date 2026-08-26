# encoding: utf-8
module Integrations::Jira::Api

JIRA_REST_API = {
    :create => {
      :method => "post",
      :rest_url => "rest/api/latest/issue",
      :content_type => "application/json"
    },
    :comment => {
      :method => "post",
      :rest_url => "rest/api/latest/issue/%{moduleId}/comment",
      :content_type => "application/json"
    },
    :update => {
      :method => "put",
      :rest_url => "rest/api/latest/issue/%{moduleId}",
      :content_type => "application/json"
    },
    :projects => {
      :method => "get",
      :rest_url => "rest/api/latest/project",
      :content_type => "application/json"
    },
    :issuetypes => {
      :method => "get",
      :rest_url => "rest/api/latest/issuetype",
      :content_type => "application/json"
    },
    :custom_field_details => {
      :method => "get",
      :rest_url => "rest/api/latest/field",
      :content_type => "application/json"
    },
    :put_transitions => {
      :method => "post",
      :rest_url => "rest/api/latest/issue/%{moduleId}/transitions?expand=transitions.fields",
      :content_type => "application/json"
    },
    :get_transitions => {
      :method => "get",
      :rest_url => "rest/api/latest/issue/%{moduleId}/transitions?transitionId",
      :content_type => "application/json"
    },
    :delete_issue => {
      :method => "delete",
      :rest_url => "rest/api/latest/issue/%{moduleId}",
      :content_type => "application/json"
    },
    :register_webhooks => {
      :method => "post",
      :rest_url => "rest/webhooks/1.0/webhook",
      :content_type => "application/json"
    },
    :available_webhooks => {
      :method =>"get",
      :rest_url =>"rest/webhooks/1.0/webhook",
      :content_type => "application/json"
    },
    :delete_webhooks => {
      :method => "delete",
      :rest_url => "rest/webhooks/1.0/webhook/%{moduleId}",
      :content_type => "application/json"
    },
    :status => {
      :method => "get",
      :rest_url => "rest/api/latest/status",
      :content_type => "application/json"
    },
    :add_attachment => {
      :method => "post",
      :rest_url => "rest/api/2/issue/%{moduleId}/attachments",
      :content_type => "application/json"
    },
    :get_users => {
      :method => "get",
      :rest_url => "rest/api/latest/user/search?startAt=0&maxResults=1000&active=true&username=%",
      :content_type => "application/json"
    },
    :current_reporter => {
      :method => "get",
      :rest_url => "rest/api/2/issue/%{moduleId}?fields=reporter",
      :content_type => "application/json"
    },
    :assignable_user => {
      :method => "get",
      :rest_url => "rest/api/2/user/assignable/search?project=%{moduleId}",
      :content_type => "application/json"
    },
    :current_status => {
      :method => "get",
      :rest_url => "rest/api/2/issue/%{moduleId}?fields=status",
      :content_type => "application/json"
    },
    get_issue_attachments: {
      method: 'get',
      rest_url: "rest/api/2/issue/%{moduleId}?fields=attachment",
      content_type: 'application/json'
    }
  }

  # :add_attachment in JIRA_REST_API object added by method
  def construct_params_for_http(method,moduleId = nil, options = {} )
    rest_url = JIRA_REST_API[method][:rest_url] % {:moduleId => moduleId}
    fieldData = {
      :username => options[:username] || @installed_app.configs_username,
      :password => options[:password] || @installed_app.configsdecrypt_password,
      :domain =>  options[:domain] || @installed_app.configs_domain,
      :rest_url => rest_url,
      :method => JIRA_REST_API[method][:method],
      :content_type => JIRA_REST_API[method][:content_type] 
    }
  end

  def make_rest_call(params,request = nil)
    res_data = @http_request_proxy.fetch(params,request)
    handle_jira_response(res_data)
  end

  def valid_response? response
    !response[:text].casecmp("NULL").zero? if response[:text]
  end

  def handle_jira_response(res_data)
    begin
      jira_data = {
        :exception => true,
        :error => "Exception: Cannot process your request",
        :json_data => ""
      }
      response_code = [200, 201, 204]
      Rails.logger.info "Jira Response Code: #{res_data[:status]}"
      if response_code.include?(res_data[:status])
        jira_data[:exception] = false 
        jira_data[:error] = "" 
        jira_data[:json_data] = valid_response?(res_data) ?  JSON.parse(res_data[:text]) :  []
      else
        Rails.logger.info "Jira Response Data: #{res_data}"
        error_data = valid_response?(res_data) ?  JSON.parse(res_data[:text]) : []
        if(error_data && error_data["errorMessages"])
            errorText = "Exception:"+error_data["errorMessages"].join(",") 
            errorText = "Exception:"+error_data["errors"].values.join(",") if (error_data["errors"] && !error_data["errors"].empty?)      
            jira_data[:error] = errorText 
            jira_data[:json_data] = error_data
            jira_data[:status] = res_data[:status]
            Rails.logger.error "#{errorText.inspect} #{res_data.inspect}"
        end
      end
      return jira_data
    rescue Exception => e
      jira_data[:exception] = true
      jira_data[:error] = "Exception: Cannot process your request"
      Rails.logger.error "Exception: Cannot process your request. \n#{e.message}\n#{e.backtrace.join("\n\t")}"
      return jira_data
    end    
  end
  
end