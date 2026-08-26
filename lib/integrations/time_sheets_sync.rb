class Integrations::TimeSheetsSync 
  include FreshbooksHelper
  include Integrations::WorkflowMax::Api

  def self.applications
    [Integrations::Constants::APP_NAMES[:freshbooks], Integrations::Constants::APP_NAMES[:workflow_max], Integrations::Constants::APP_NAMES[:harvest], Integrations::Constants::APP_NAMES[:quickbooks]]
  end

  def self.update(time_entry, user)
    applications.each do |app_key|
      installed_app = Account.current.installed_applications.with_name(app_key)
      next if installed_app.blank?  
      Integrations::TimeSheetsSync.send(app_key, installed_app.first, time_entry, user) unless time_entry.blank?
    end
  end

  def self.freshbooks(inst_app, timeentry, user)
    integrated_resource = timeentry.integrated_resources.find_by(installed_application_id: inst_app)
    return unless integrated_resource.present? && !timeentry.timer_running
    if  inst_app.configs[:inputs]['api_url'].nil?
      update_v2_freshbooks(inst_app, timeentry, integrated_resource)
    else
      domain = inst_app.configs[:inputs]['api_url'].split('//')[1]
      key = inst_app.configs[:inputs]['api_key']
      params = { domain: domain, ssl_enabled: "true", content_type: "application/xml", accept_type: "application/xml", username: key, password: 'X' }
      notes = Liquid::Template.parse(inst_app.configs[:inputs]['freshbooks_note']).render('ticket' => timeentry.workable)
      params[:body] = FRESHBOOKS_UPDATE_REQ.render('time_entry_id' => integrated_resource.remote_integratable_id, 'hours' => timeentry.hours, 'notes' => "#{timeentry.note}\n#{notes}")
      hrp_request(params, "post", "FRESHBOOKS_UPDATE_REQ")
    end
  end

  def self.workflow_max(inst_app,timeentry,user)
    integrated_resource = timeentry.integrated_resources.find_by(installed_application_id: inst_app)
    return if integrated_resource.blank?
    workflowmax_timesheet_update_by_oauth(inst_app, timeentry, integrated_resource) and return if inst_app["configs"][:inputs]["oauth_token"].present?
    domain = "api.workflowmax.com" #a global api access url 
    apikey = auth_keys(inst_app)
    params = { :domain => domain, :ssl_enabled => "true", :content_type => "application/xml", :accept_type => "application/xml" }
    wfm_time_entry = wfm_fetch_timeentry(params,apikey,integrated_resource.remote_integratable_id)
    minutes = (timeentry.hours.to_f*60).ceil
    notes = Liquid::Template.parse(inst_app.configs[:inputs]['workflow_max_note']).render('ticket'=>timeentry.workable)
    wfm_time_entry.merge!('time_entry_id'=>integrated_resource.remote_integratable_id,'hours'=> "#{minutes}",'notes'=>"#{timeentry.note}\n#{notes}")
    wfm_update_timeentry(params,apikey,wfm_time_entry)
  end

  def self.harvest(inst_app,timeentry,user)
    integrated_resource = timeentry.integrated_resources.find_by(installed_application_id: inst_app)
    return if integrated_resource.blank?
    domain = inst_app.configs[:inputs]['domain'] #fetching domain for installed app
    user_credential = inst_app.user_credentials.find_by(user_id: user)
    rest_url = "daily/update/#{integrated_resource.remote_integratable_id}"
    params = harvest_params(user_credential,timeentry,rest_url)
    params.merge!(:domain=>domain)
    response = hrp_request(params,"post","HARVEST_UPDATE_REQ")
  end

  def self.quickbooks(inst_app, timeentry, user)
    integrated_resource = timeentry.integrated_resources.find_by(installed_application_id: inst_app)
    return if (integrated_resource.blank? || is_timeactivity_disabled?(inst_app))
    params = quickbooks_params('post', "v3/company/" + inst_app.configs[:inputs]['company_id'] + "/timeactivity", inst_app.configs[:inputs]['oauth_token'])
    quickbooks_timeentry = quickbooks_fetch_timeentry(inst_app, integrated_resource.remote_integratable_id)
    quickbooks_timeentry["hours"] = timeentry.hours.to_f.floor
    quickbooks_timeentry["minutes"] = ((timeentry.hours.to_f * 60) % 60).round
    quickbooks_timeentry["notes"] = quickbooks_timeentry["Description"].to_json
    params[:body] = QUICKBOOKS_UPDATE_REQ.render(quickbooks_timeentry)
    response = hrp_request(params, "post", "QUICKBOOKS_UPDATE_REQ")
  end

  private
    def self.workflowmax_timesheet_update_by_oauth(inst_app, timeentry, integrated_resource)
      time_sheet_sync = Integrations::TimeSheetsSync.new
      time_sheet_sync.update_workflowmax_time_entry(inst_app, timeentry, integrated_resource)
    end

    def self.hrp_request(params,method,oper)
      hrp = HttpRequestProxy.new
      requestParams = { :method => method, :user_agent => "_" }
      if params[:auth_type] == 'OAuth' 
        requestParams.merge!({:auth_header => params[:auth_header]})
        params.extract!(:auth_header)
      end
      response = hrp.fetch_using_req_params(params,requestParams)
      Rails.logger.debug "HttpProxy Request Error:: #{oper}:: #{response[:status]}" unless(response[:status]&.to_s !~ /^2/)
      response
    end
    
    def self.auth_keys(installed_app)
      apikey = installed_app.configs[:inputs]['api_key']
      account_key = installed_app.configs[:inputs]['account_key']
      return "?apiKey=#{apikey}&accountKey=#{account_key}" #authentication part 
    end

    def self.update_v2_freshbooks(inst_app, timeentry, integrated_resource)
      a = Integrations::TimeSheetsSync.new
      a.check_and_refresh_oauth_token(inst_app)
      options = {
        token: inst_app.configs[:inputs]['oauth_token'],
        businessId: inst_app.configs[:inputs]['company_id'],
        body: {time_entry: {
            is_logged: true,
            started_at: timeentry.start_time.iso8601,
            duration: timeentry.time_spent,
            client_id: integrated_resource[:config_data][:time_entry][:client_id],
            project_id: integrated_resource[:config_data][:time_entry][:project_id],
            task_id: integrated_resource[:config_data][:time_entry][:task_id],
            billable: integrated_resource[:config_data][:time_entry][:billable]
        }},
       time_entry_id: integrated_resource.remote_integratable_id
      }
      res = a.get_response_from_freshbooks(:update_time_entry, options)
      Rails.logger.info "Freshbooks Timesheet Update res From timesync :: #{res}"
    end

    def self.wfm_fetch_timeentry(params,auth_keys,remote_integratable_id)
      rest_url = "time.api/get/#{remote_integratable_id}"+auth_keys
      params.merge!({:rest_url=>rest_url})
      response = hrp_request(params,"get","WFM_GET_TIME")
      parse_wfm_response(response)
    end

    def self.wfm_update_timeentry(params,auth_keys,wfm_time_entry)
      rest_url = "time.api/update"+auth_keys
      params.merge!({:rest_url=>rest_url})
      params[:body] = WFM_UPDATE_REQ.render(wfm_time_entry)
      hrp_request(params,"put","WFM_UPDATE_TIME")
    end

    def self.parse_wfm_response(response)
      xml = Nokogiri::XML(response[:text])
      date = xml.css("Date").text
      date =  Time.iso8601(date).strftime('%Y%m%d')
      wfm_time_entry = {'staff_id'=>xml.css("Time Staff ID").text,'task_id' => xml.css("Time Task ID").text,'job_id' => xml.css("Time Job ID").text,'date'=>date}
    end

    def self.quickbooks_fetch_timeentry(installed_app, remote_integratable_id)
      rest_url = "v3/company/" + installed_app.configs[:inputs]['company_id'] + "/timeactivity/" + remote_integratable_id
      params = quickbooks_params('get', rest_url, installed_app.configs[:inputs]['oauth_token'])
      response = hrp_request(params, "get", "QUICKBOOKS_UPDATE_REQ")
      parse_quickbooks_response(response)
    end

    def self.parse_quickbooks_response(response)
      JSON.parse(response[:text])["TimeActivity"]
    end

    def self.harvest_params(credential,timeentry,rest_url)
      password = Base64.decode64(credential.auth_info[:password])
      params = {:ssl_enabled => "true", :rest_url=>rest_url, :content_type => "application/xml", :accept_type => "application/xml", :username => credential.auth_info[:username], :password => password }
      params[:body] = HARVEST_UPDATE_REQ.render('hours'=>timeentry.hours)
      params
    end

    def self.quickbooks_params(method, rest_url, access_token)
      params = {
        :ssl_enabled => true,
        :rest_url => rest_url,
        :auth_type => "OAuth",
        domain: Rails.env.production? ? 'https://quickbooks.api.intuit.com' : 'https://sandbox-quickbooks.api.intuit.com',
        :method => method,
        :app_name => "quickbooks",
        :auth_header => "Bearer #{access_token}"
      }
      params
    end

    def self.is_timeactivity_disabled?(inst_app)    
      (inst_app.configs_timeactivity.present? && !inst_app.configs_timeactivity.to_bool)
    end

    #Request Templates for the update operations on the third party apps.
    FRESHBOOKS_UPDATE_REQ =  Liquid::Template.parse('<?xml version="1.0" encoding="utf-8"?><request method="time_entry.update"><time_entry><time_entry_id>{{time_entry_id}}</time_entry_id><hours>{{hours}}</hours><notes><![CDATA[{{notes}}]]></notes></time_entry></request>')
  
    WFM_UPDATE_REQ = Liquid::Template.parse('<Timesheet><ID>{{time_entry_id}}</ID><Job>{{job_id}}</Job><Task>{{task_id}}</Task><Staff>{{staff_id}}</Staff><Date>{{date}}</Date><Minutes>{{hours}}</Minutes><Note><![CDATA[{{notes}}]]></Note></Timesheet>')

    HARVEST_UPDATE_REQ = Liquid::Template.parse('<request><hours>{{hours}}</hours></request>')

    QUICKBOOKS_UPDATE_REQ = Liquid::Template.parse('{"TxnDate" : "{{TxnDate}}", "NameOf" : "Employee", "EmployeeRef" :  {"name" : "{{EmployeeRef.name}}", "value" : "{{EmployeeRef.value}}"}, "CustomerRef" :  {"name" : "{{CustomerRef.name}}", "value" : "{{CustomerRef.value}}"}, "ItemRef" : {"name" : "{{ItemRef.name}}", "value" : "{{ItemRef.value}}"}, "BillableStatus" : "{{BillableStatus}}", "HourlyRate" : {{HourlyRate}}, "Hours" : {{hours}}, "Minutes" : {{minutes}}, "Id" : {{Id}}, "SyncToken" : {{SyncToken}}, "Description" : {{notes}}}')


end
