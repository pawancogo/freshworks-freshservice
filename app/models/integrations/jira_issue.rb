require 'rubygems'
require 'json'
require 'open-uri'
require 'net/http/post/multipart'

class Integrations::JiraIssue
  include Integrations::Jira::Api
  include Redis::IntegrationsRedis
  include Integrations::Jira::Helper
  include Integrations::AttachmentsHelper

  REMOTE_FILE_FETCH_TIMEOUT = 30

  def initialize(installed_app)
    @http_request_proxy = HttpRequestProxy.new
    @installed_app = installed_app unless installed_app.blank?
  end

  def fetch_jira_projects_issues
    project_issue_hash = {
      :res_projects => [],
      :res_issues => []
    }
    http_parameter = construct_params_for_http(:projects)
    res_data = make_rest_call(http_parameter)
    project_issue_hash[:res_projects] = res_data[:json_data] unless (res_data[:exception])
    http_parameter = construct_params_for_http(:issuetypes)
    return project_issue_hash
  end

  def create(params)
    if params["body"]
      params["body"] = JSON.parse(params["body"])
      if params["body"]["fields"]
        params["body"] = params["body"].to_json
      end
    end
    http_parameter = construct_params_for_http(:create)
    http_parameter[:body] = params[:body]
    res_data = make_rest_call(http_parameter)
    if(!res_data[:exception] && res_data[:json_data]  && res_data[:json_data]["key"])
      params['integrated_resource']={}
      params['integrated_resource']['remote_integratable_id'] = res_data[:json_data]["key"]
      params['integrated_resource']['local_integratable_id'] = params[:local_integratable_id]
      params['integrated_resource']['local_integratable_type'] = params[:local_integratable_type]
      params[:remote_key] = params['integrated_resource']['remote_integratable_id']
      params[:application_id] = @installed_app.application_id
      params['integrated_resource'] = params['integrated_resource'].permit(accessible_params)
      newIntegratedResource = Integrations::IntegratedResource.createResource(params)
      params[:operation] = "update"
      SidekiqWorker::enqueue(Integrations::JiraWorker,params)
      return newIntegratedResource
    else
      return res_data
    end
  end

  def link_issue(params)
    res_data = update(params)
    unless(res_data[:exception])
      custom_field_id = @installed_app.configs[:inputs]['customFieldId']
      params['integrated_resource']={}
      params['integrated_resource']['remote_integratable_id'] = params[:remote_key]
      params['integrated_resource']['local_integratable_id'] = params[:local_integratable_id]
      params['integrated_resource']['local_integratable_type'] = params[:local_integratable_type]
      params[:application_id] = @installed_app.application_id
      params['integrated_resource'] = params['integrated_resource'].permit(accessible_params)
      newIntegratedResource = Integrations::IntegratedResource.createResource(params).as_json
      newIntegratedResource['integrated_resource']["custom_field"]=custom_field_id unless custom_field_id.blank?
      params[:operation] = "link_issue"
      SidekiqWorker::enqueue(Integrations::JiraWorker,params)
      return newIntegratedResource
    else
      res_data
    end
  end

  def unlink_issue(params)
    params['integrated_resource']={}
    params['integrated_resource']['id']=params[:id]
    params['integrated_resource']['account'] = @installed_app.account
    if @installed_app.configs_customFieldId
      res_data = update(params)
    end
    Integrations::IntegratedResource.deleteResource(params)
    return {:status=> :success}
  end

  def update_desc(params, local_issue_obj)
      custom_desc = "Freshservice Ticket #{params[:localIssue_data]}"
      req_data = create_description(local_issue_obj, custom_desc)
      http_parameter = construct_params_for_http(:update, params[:remote_key])
      http_parameter[:body] = req_data.to_json
      res_data = make_rest_call(http_parameter)
      Rails.logger.error("Jira Error when creating Description with Attachments ") if(res_data && res_data[:exception])
  end

  #need to work on this
  def update(params, retry_flag = true)
    customField_args = customFieldChecker
    res_data = nil
    custom_field_id = customField_args[:customFieldId]
    custom_field_data = (customField_args[:customFieldName] == "#{AppConfig["app_name"]} Tickets" || customField_args[:customFieldName] == "Freshservice Tickets") ? params[:localIssue_data] : params[:localIssue_url]
    if(custom_field_id)
      req_data ={
        :update => {
          custom_field_id => [{
                                :set => custom_field_data
          }]
        }
      }
      http_parameter = construct_params_for_http(:update,params[:remote_key])
      http_parameter[:body] = req_data.to_json
      res_data = make_rest_call(http_parameter)
    else
      return customField_update_as_comment(Account.current.id, params[:local_integratable_id], params[:remote_key], params[:localIssue_data])
    end
    if(res_data && res_data[:exception] && custom_field_id)
      delete_custom_field
      if retry_flag
        res_data = update(params, false) 
      else
        return customField_update_as_comment(Account.current.id, params[:local_integratable_id], params[:remote_key], params[:localIssue_data])
      end
    end
    res_data
  end

  def construct_attachment_params(issue_id, note_data)
    note_attachment = note_data.attachments
    note_attachment |= Helpdesk::Attachment.find(@inline_attachment_ids) if @inline_attachment_ids.present?
    return if note_attachment.empty?
    http_parameter = construct_params_for_http(:add_attachment, issue_id)
    url = URI.parse("#{http_parameter[:domain]}/#{http_parameter[:rest_url]}")
    add_attachment(http_parameter, url, note_attachment)
  end

  def get_issue_attachments(issue_id, file_names)
    http_parameter = construct_params_for_http(:get_issue_attachments, issue_id)
    res_data ||= make_rest_call(http_parameter)
    return [] if res_data[:exception]
    all_attachments = res_data.dig(:json_data, 'fields', 'attachment')
    return [] unless all_attachments.present?
    filter_attachments(all_attachments, file_names)
  end

  def filter_attachments(all_attachments, file_names)
    all_attachments.each_with_object([]) do |attachment, filtered_attachments|
      next unless file_names.include?(attachment['filename'])
      file_obj = nil
      begin
        file_obj = Timeout.timeout(REMOTE_FILE_FETCH_TIMEOUT) do
          RemoteFile.new(attachment['content'], @installed_app.configs_username, @installed_app.configsdecrypt_password, attachment['filename'])
        end
      rescue
        Rails.logger.debug "Timeout::Error:: #{attachment['filename']}"
        next
      end
      filtered_attachments << {
        content: file_obj,
        content_file_name: attachment['filename'],
        content_file_size: attachment['size'],
        content_content_type: attachment['mimeType']
      }
    end
  end

  def add_attachment(request_params, url, attachments)
    attachments.each do |attachment|
      attachment_url = CloudAdapter::Storage.url_for(attachment.content.path, attachment.content.bucket_name, expires_in: 300, secure: true, response_content_type: attachment.content_content_type)
      begin
        web_contents = URI.open(attachment_url)
      rescue Timeout::Error
        Rails.logger.debug "Timeout::Error: #{params}\n"
        next
      rescue
        Rails.logger.debug "Connection failed: #{params}\n"
        next
      end
      req = Net::HTTP::Post::Multipart.new url.path, "file" => UploadIO.new(web_contents, attachment.content_content_type, attachment.content_file_name)
      req["X-Atlassian-Token"] = 'nocheck'
      req.basic_auth request_params[:username], request_params[:password]
      http = Net::HTTP.new(url.host, url.port)
      begin
        res = Net::HTTP.start(url.host, url.port,:use_ssl => url.scheme == 'https') do |http|
           http.request(req)
        end
      rescue Timeout::Error
        Rails.logger.debug "Timeout::Error: #{params}\n and Attachment Response body: #{res.body}"
      rescue
        Rails.logger.debug "  Attachment Response body: #{res.body}"
      end
    end
  end

  def push_existing_notes_to_jira(issue_id, local_issue_obj)
    obj_mapper = Integrations::ObjectMapper.new(@installed_app)
    local_notes = (local_issue_obj.class.name == "Helpdesk::Ticket") ? local_issue_obj.notes.visible.exclude_source('meta') : local_issue_obj.notes.visible
    local_notes.each do |note|
        mapped_data = obj_mapper.map_it(Account.current.id, "add_comment_in_jira" , note, :ours_to_theirs, [:map])
        @inline_attachment_ids = obj_mapper.instance_variable_get(:@inline_attachment_ids)
        mapped_data += get_attachments_string(note.attachments) unless exclude_attachment?(@installed_app)
        construct_attachment_params(issue_id, note) unless exclude_attachment?(@installed_app)
        response = add_comment(issue_id, mapped_data)
        jira_key = Redis::RedisKeys::INTEGRATIONS_JIRA_NOTIFICATION % {:account_id=> Account.current.id, :local_integratable_id=> local_issue_obj.id, :remote_integratable_id=> issue_id}
        set_integ_redis_key(jira_key, "true", 240)
    end
  end

  def add_comment(issueId, localIssueText)
    req_data = {
        :body => localIssueText
      }
      comment_data = construct_params_for_http(:comment,issueId)
      comment_data[:body] = req_data.to_json
      make_rest_call(comment_data, nil)
  end

  def delete(params)
    params['integrated_resource']={}
    params['integrated_resource']['remote_integratable_id'] = params[:remote_integratable_id]
    params['integrated_resource']['account'] = @installed_app.account
    http_parameter = construct_params_for_http(:delete_issue,params[:remote_integratable_id])
    res_data = make_rest_call(http_parameter)
    unless(res_data[:exception])
      status = Integrations::IntegratedResource.delete_resource_by_remote_integratable_id(params)
      {:status=>status}
    else
      res_data
    end
  end

  def delete_custom_field
    @installed_app[:configs][:inputs]['customFieldId'] = nil
    @installed_app.disable_observer = true
    @installed_app.save!
  end

  def authenticate
    body_content ={ :username => @installed_app.configs_username,
                    :password => @installed_app.configsdecrypt_password}.to_json
    jira_rest_api_auth = {
          :rest_url => "rest/auth/1/session",
          :domain => @installed_app.configs_domain,
          :method => "post",
          :body => body_content
    }
    make_rest_call(jira_rest_api_auth);
  end

  def update_status(issue_id, new_status)
      current_status = jira_current_status(issue_id)
      return {:exception => true} if current_status && current_status == new_status
      ava_actions = get_available_status(issue_id)
      ava_actions["transitions"].each { |action|
        return progress_work_flow_action(issue_id, action["id"]) if (action["to"]["name"] == new_status)
      } if ava_actions
      Rails.logger.error "JIRA Issue not updated for #{issue_id}.  #{new_status} is not a valid status."
      return {:exception => true}
  end

  def get_jira_status(options)
    options ||= {}
    request_header = construct_params_for_http(:status, nil, options)
    res_data = make_rest_call(request_header, nil)
    res_data[:exception] ? [] : res_data[:json_data]
  end

  private

  def create_description(local_issue_obj, base_desc)
    desc_text = resolve_inline_attachments(local_issue_obj.description_html)
    {
      fields: {
        description: desc_text.presence ? "#{base_desc}. #{desc_text}" : base_desc
      }
    }
  end

  def modify_inline_text(text, image, attachment_name)
    text.gsub(image, " !#{attachment_name}! ")
  end

  def getCustomFieldDetails
    fieldData = construct_params_for_http(:custom_field_details)
    customData=make_rest_call(fieldData)
    unless (customData[:exception])
      customData[:json_data].each do |customField|
        if(customField["name"] == "#{AppConfig["app_name"]} Tickets" || customField["name"] == "#{AppConfig["app_name"]} Public Tickets" || customField["name"] == "Freshservice Tickets")
          return {:customFieldId => customField["id"],:customFieldName => customField["name"]}
        end
      end
    end
    return {}
  end

  def customFieldChecker
    if @installed_app.configs_customFieldId
      customField_args = {
          :customFieldId => @installed_app.configs_customFieldId,
          :customFieldName => @installed_app.configs_customFieldName
      }
      return customField_args
    else
      return populate_custom_field
    end
  end

  def populate_custom_field
    begin
      custom_field_args = getCustomFieldDetails
    rescue Exception => e
      Rails.logger.error "Problem in fetching the custom field. \t#{e.message}"
    end
    if !custom_field_args.empty? and custom_field_args[:customFieldId]
      @installed_app[:configs][:inputs]['customFieldId'] = custom_field_args[:customFieldId]
      @installed_app[:configs][:inputs]['customFieldName'] = custom_field_args[:customFieldName]
      @installed_app.disable_observer = true
      @installed_app.save!
    end
    return custom_field_args;
  end

  def customField_update_as_comment(account_id, local_integratable_id, remote_integratable_id, localIssue_data) 
    jira_key = Redis::RedisKeys::INTEGRATIONS_JIRA_NOTIFICATION % {:account_id=> account_id, :local_integratable_id=> local_integratable_id, :remote_integratable_id=> remote_integratable_id}
    set_integ_redis_key(jira_key, "true", 240)
    comment_data = "#{AppConfig["app_name"]} issue linked to Jira:\n #{localIssue_data}\n"
    res_data = add_comment(remote_integratable_id, comment_data)
    if res_data && res_data[:exception]
      remove_integ_redis_key(jira_key) # The key will expire within 4 mins.
    end
    return res_data
  end

  def jira_current_status(issue_id)
    current_status_req = construct_params_for_http(:current_status, issue_id)
    res_data = make_rest_call(current_status_req, nil)
    res_data[:exception] ? false : res_data[:json_data]["fields"]["status"]["name"]
  end

  def get_available_status(issue_id)
    ava_actions_data = construct_params_for_http(:get_transitions,issue_id)
    res_data = make_rest_call(ava_actions_data, nil)
    res_data[:exception] ? false : res_data[:json_data]
  end

  
  def progress_work_flow_action(issue_id, action)
    req_data = {
      "transition" => {
        "id" => action
      }
    }
    progress_work_flow_data = construct_params_for_http(:put_transitions,issue_id)
    progress_work_flow_data[:body] = req_data.to_json
    make_rest_call(progress_work_flow_data, nil)
  end

  def accessible_params
    Integrations::Constants::INTEGRATED_RESOURCE_PERMITTED_PARAMS
  end
end
