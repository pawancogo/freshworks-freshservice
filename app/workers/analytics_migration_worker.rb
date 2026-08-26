# frozen_string_literal: true
# :nocov:
class AnalyticsMigrationWorker < BaseWorker
  sidekiq_options queue: :scripts
  def perform(args = {})
    # AnalyticsMigrationWorker.new.perform(pod_name: 'sriram1234556', script_no: 1234, region: 'us', accounts: [1])
    # AnalyticsMigrationWorker.new.perform(pod_name: 'msd523546453', script_no: 475564, region: 'euc', timeout_ms: 900000, accounts: [1])
    migration_const_obj = AnalyticsMigrationConstants.new(args)
    AnalyticsAccountsMigrator.new(migration_const_obj, args[:accounts]).migrate_widgets
  end
end

class AnalyticsMigrationConstants
  attr_accessor :region, :pod_name, :script_no, :timeout, :account_redis_key, :csv_file_path, :log_path, :stop_execution_key, :account_restart_key
  def initialize(args = {})
    @region = args[:region] || :us
    @pod_name = args[:pod_name] || "#{@region}_pod_get_edit_#{Time.now.utc.strftime("%F-%T")}"
    @script_no = args[:script_no] || 1
    @timeout = args[:timeout_ms] || 600000
    @account_redis_key = "get_api_test_#{@pod_name.downcase}_#{@script_no}".to_sym
    Rails.logger.info("Pod name value is #{@pod_name} and account_redis_key value is #{@account_redis_key}")
    @csv_file_path = Rails.root.join('tmp', "get_edit_api_logs_#{@pod_name}_#{@script_no}.csv").to_s
    @log_path = Rails.root.join('tmp', "get_edit_api_logs_#{@account_redis_key}_#{@script_no}.txt").to_s
    @stop_execution_key = "STOP_SCRIPT_EXECUTION_GET_API:#{@pod_name}:#{@script_no}"
    @account_restart_key = "ACCOUNT_RESTART_KEY:#{@pod_name}:#{@script_no}:%{account_id}"
  end
end

class AnalyticsAccountsMigrator
  attr_accessor :accounts, :all_accounts, :migration_const_obj
  def initialize(migration_const_obj, accounts = [])
    @accounts = accounts
    @migration_const_obj = migration_const_obj
    @all_accounts = []
  end

  def migrate_single_account(account, csv_obj)
    return 1 if $redis_others.sismember(migration_const_obj.account_redis_key, account.id)
    break_script_execution = $redis_others.get(migration_const_obj.stop_execution_key).presence.to_i
    return -1 if break_script_execution == -1
    all_accounts << account.id
    res = AnalyticsTFWidgetMigration.new(account, csv_obj, migration_const_obj).retrieve_widgets_data
    return 1 if res == true
    sleep(3)
  end

  def migrate_widgets
    control_flow = 0
    CSVBridge.open(migration_const_obj.csv_file_path, 'w') do |csv_obj|
      csv_obj << ['Account ID', 'Text Fields Count', 'Field1 Column Name', 'Field 1 - Get API Schedules Impacted', 'Field 1 - Get API Reports Impacted', 'Field2 Column Name', 'Field 2 - Get API Schedules Impacted', 'Field 2 - Get API Reports Impacted', 'Field3 Column Name', 'Field 3 - Get API Schedules Impacted', 'Field 3 - Get API Reports Impacted',  'Edit API Schedules Impacted', 'Edit API Reports Impacted']
      accounts.each do |account_id|
        begin
          Sharding.select_shard_of(account_id) do
            begin
              account = Account.fetch_by_id(account_id).make_current
              control_flow = migrate_single_account(account, csv_obj)
              break if control_flow == 1 || control_flow == -1
            rescue => err
              Rails.logger.error "Error has occurred while migrating - #{err.message} - #{err.backtrace[0..5]}"
            end
          end
        rescue ActiveRecord::RecordNotFound, DomainNotReady => acc_err
          Rails.logger.error "Error occurred in Acc ID - #{account_id} - #{acc_err}"
        end
        break if control_flow == -1
      end
    end
    migrated_accounts_list(control_flow)
  end

  def migrated_accounts_list(control_flow)
    migrated_accounts = $redis_others.smembers(migration_const_obj.account_redis_key).map!(&:to_i)
    non_migrated_accounts = all_accounts - migrated_accounts
    Rails.logger.info("Migrated accounts are #{migrated_accounts} and non_migrated_accounts are #{non_migrated_accounts}")
    send_email(migrated_accounts, non_migrated_accounts)
    $redis_others.del(migration_const_obj.account_redis_key) if control_flow != -1
    delete_files
  end

  def send_email(migrated_accounts, non_migrated_accounts)
    mail_args = { content: "<p> Migrated Accounts - #{migrated_accounts} <p> Non Migrated Accounts - #{non_migrated_accounts} </p>", to: 'sriram.muralishankar@freshworks.com', cc: ['amala.ray@freshworks.com'], subject: "Get API Logs - Pod - #{migration_const_obj.pod_name} - Script #{migration_const_obj.script_no}" }
    mail_args[:content] =  "#{mail_args[:content]} Get and Edit Api Response \n #{File.read(migration_const_obj.log_path)}" if File.exist?(migration_const_obj.log_path)
    attachments = []
    [migration_const_obj.log_path, migration_const_obj.csv_file_path].each { |file_name| attachments << file_name if File.exist?(file_name) }
    mail_args[:attachments] = attachments if attachments.present?
    CustomMailer.post(mail_args).deliver_custom
  end

  def delete_files
    [migration_const_obj.log_path, migration_const_obj.csv_file_path].each { |file_name| File.delete(file_name) if File.exist?(file_name) }
  end
end

class AnalyticsTFWidgetMigration
  GET_API_ENDPOINT = '/api/meta/reports-by-attribute'
  EDIT_API_ENDPOINT = '/api/meta/reports/attributes-by-account'
  LOGIN_URL = "#{FRESHVISUALS_CONFIG['base_url']}/login"
  PROXY_ERR = 502
  SKIPPED_ERR_CODES = [0, PROXY_ERR]
  SUCCESS_CODES = (200...300).to_a
  SKIPPED_ERR_AND_SUCCESS_CODES = SKIPPED_ERR_CODES.concat(SUCCESS_CODES)
  BASE_URL = {
    us: 'https://analytics-us-portal-blue-alb-234336890.us-east-1.elb.amazonaws.com',
    euc: 'https://analytics-euc-portal-blue-alb-1503406864.eu-central-1.elb.amazonaws.com',
    au: 'https://analytics-au-portal-blue-alb-163991870.ap-southeast-2.elb.amazonaws.com',
    ind: 'https://analytics-ind-portal-blue-alb-50216896.ap-south-1.elb.amazonaws.com'
  }
  include Itil::AnalyticReports::AuthHelper

  attr_accessor :account, :account_logs, :csv_obj, :break_script_execution, :migration_const_obj
  def initialize(account, csv_obj, migration_const_obj)
    @account = account
    @account_logs = []
    @csv_obj = csv_obj
    @migration_const_obj = migration_const_obj
    @break_script_execution = false
  end

  def api_endpoint(request_type = 'GET')
    "#{BASE_URL[migration_const_obj.region.to_sym]}#{self.class.const_get("#{request_type}_API_ENDPOINT")}"
  end

  def current_portal
    Account.current.portals.first
  end

  def write_to_file
    file_name = migration_const_obj.log_path
    begin
      file_obj = File.open(file_name, 'a+') do |file|
        file << "******************\n\n"
        file << "Logs for account id #{account.id} starts here\n\n\n\n"
        file << account_logs.join("\n\n\n\n")
        file << "******************\n\n"
      end
    ensure
      file_obj.close
    end
  end

  def x_auth_token
    sys_usr = account.system_user_from_cache
    token = user_authorization_token(sys_usr).to_s
    payload = { auth: token, appName: 'freshservice' }.to_json
    headers = { 'Content-Type': 'application/json' }
    response = ServiceHelpers::ServiceClient.new(headers, payload, :post, LOGIN_URL, :freshvisuals).make_request
    raise RequestFailedError.new(response) unless response.code == 200
    return JSON.parse(response)['response']['authToken']
  end

  def compare_get_edit_api_response(get_api_response, edit_api_response)
    get_response, edit_response = extract_get_edit_api_json(get_api_response, edit_api_response)
    (account_logs << "Get/Edit Response is blank for account - #{account.id}\n" << "Get response is #{get_response}" << "Edit response is #{edit_response}") and return if get_response.blank? || edit_response.blank?
    CustomMailer.post({content: "FailedAccountsAttributes present in EDIT Api response #{edit_response}. Account ID - #{account.id}", to: 'sriram.muralishankar@freshworks.com', cc: ['amala.ray@freshworks.com'], subject: "FailedAccountsAttributes present in EDIT Api response. Account ID - #{account.id} - #{migration_const_obj.account_redis_key} Script"}).deliver_custom if edit_response.present? && edit_response['FailedAccountsAttributes'].present?
    get_reports_count_mismatch(get_response, edit_response)
  end

  def extract_get_edit_api_json(get_api_response, edit_api_response)
    get_response = get_api_response&.dig('response', 'AccountReportsAndAdvancedSchedule', "#{account.id}")
    account_logs << "compare edit_api_response - #{edit_api_response}"
    edit_response = edit_api_response&.dig('response')
    [get_response, edit_response]
  end

  def get_reports_count_mismatch(get_response, edit_response)
    get_response_count = Hash.new(0)
    get_response.each do |response|
      get_response_count['TotalAdvanceSchedulesImpacted'] += response['TotalAdvanceSchedulesImpacted']
      get_response_count['TotalReportsImpacted'] += response['TotalReportsImpacted']
    end
    return if get_response_count['TotalAdvanceSchedulesImpacted'].eql?(edit_response['TotalAdvanceSchedulesImpacted']) && get_response_count['TotalReportsImpacted'].eql?(edit_response['TotalReportsImpacted'])
    account_logs << "There's a mismatch in Get API and Edit Api response for account - #{account.id}" << "Get response is #{get_response}" << "Edit response is #{edit_response}"
  end

  def perform_edit_api?(get_api_response)
    get_response = get_api_response&.dig('response', 'AccountReportsAndAdvancedSchedule', "#{account.id}")
    perform_migration = false
    get_response&.each do |response|
      if response['TotalAdvanceSchedulesImpacted'] > 0 || response['TotalReportsImpacted'] > 0
        perform_migration = true
        break
      end
    end
    perform_migration
  end

  def compare_responses(get_api_response, edit_api_response)
    get_api_response.each_with_index do |_val, idx|
      compare_get_edit_api_response(get_api_response[idx], edit_api_response[idx])
    end
  end

  def write_to_csv(get_api_response, edit_api_response, data = {})
    get_api_response.each_with_index do |_val, idx|
      get_response = get_api_response[idx]&.dig('response', 'AccountReportsAndAdvancedSchedule', "#{account.id}")
      edit_response = edit_api_response[idx]&.dig('response')
      account_logs << "Inside write_to_csv - #{get_response},  #{edit_response}"
      write_api_result_to_csv(get_response, edit_response, data)
    end
  end

  def write_api_result_to_csv(get_response, edit_response, data = {})
    if get_response.blank? || edit_response.blank?
      csv_obj << [account.id, data[:text_fields_count], '-', '-', '-', '-', '-', '-', '-', '-', '-', '-', '-']
    else
      fields_response_hash = get_api_fields_response_hash(get_response)
      csv_obj << [account.id, data[:text_fields_count], fields_response_hash.dig('field_1', :attribute_name), fields_response_hash.dig('field_1', :schedules_count), fields_response_hash.dig('field_1', :reports_count), fields_response_hash.dig('field_2', :attribute_name), fields_response_hash.dig('field_2', :schedules_count), fields_response_hash.dig('field_2', :reports_count), fields_response_hash.dig('field_3', :attribute_name), fields_response_hash.dig('field_3', :schedules_count), fields_response_hash.dig('field_3', :reports_count), edit_response.dig('TotalAdvanceSchedulesImpacted'), edit_response.dig('TotalReportsImpacted')]
    end
  end

  def get_api_fields_response_hash(get_response)
    fields_response_hash = {}
    get_response.each_with_index do |res, index|
      fields_response_hash["field_#{index + 1}"] = { schedules_count: res['TotalAdvanceSchedulesImpacted'], reports_count: res['TotalReportsImpacted'], attribute_name: res['attribute_name'] }
    end
    fields_response_hash
  end

  def make_api_call(req_body, req_options)
    response_body = {}
    response_code = 0
    begin
      headers = {'x-auth-token' => x_auth_token, 'appName' => WorkspaceStrategies::Helpers::Analytics.fetch('client_name'), 'Content-Type' => 'application/json'}
      typhoeus_request = Typhoeus::Request.new(req_options[:url], method: req_options[:req_type], body: req_body.to_json, headers: headers, timeout_ms: migration_const_obj.timeout, ssl_verifypeer: false, ssl_verifyhost: 0, connecttimeout: 420)
      typhoeus_request.on_failure do |response|
        response_code = response.code
        Rails.logger.info("#{req_options[:req_type]} API Failure Response for account ID - #{account.id} - Status code is #{response.code} and Raw Response is #{response.body} and Time Taken is #{response.time}")
        account_logs << "#{req_options[:req_type]} API Failure Response for account ID - #{account.id} - Status code is #{response.code} and Raw Response is #{response.body} and Time Taken is #{response.time}"
      end
      typhoeus_request.on_success do |response|
        response_code = response.code
        response_body = JSON.parse(response.body)
        Rails.logger.info("#{req_options[:req_type]} API Success Response for account ID - #{account.id} - Status code is #{response.code} and Raw Response is #{response.body} and Time Taken is #{response.time}")
        account_logs << "#{req_options[:req_type]} API Success Response for account ID - #{account.id} - Status code is #{response.code} and Raw Response is #{response.body} and Time Taken is #{response.time}"
      end
      typhoeus_request.run
    rescue => err
      response_code = err.response.code if err.try(:response).try(:code)
      Rails.logger.info("Error occurred during #{req_options[:req_type]} Api call - Response for account ID - #{account.id} - #{err.message} - #{err.backtrace[0..5]}")
      account_logs << "Error occurred during #{req_options[:req_type]} Api call - Response for account ID - #{account.id} - #{err.message} - #{err.backtrace[0..5]}"
    end
    if response_code.eql?(PROXY_ERR)
      CustomMailer.post({content: "502 status code received for get request. Account ID - #{account.id} method #{req_options[:req_type]}", to: 'sriram.muralishankar@freshworks.com', cc: ['amala.ray@freshworks.com'], subject: "502 Status code for #{migration_const_obj.account_redis_key} Script"}).deliver_custom
      sleep(1.minute)
    elsif response_code.eql?(401)
      CustomMailer.post({content: "401 status code received for Account ID - #{account.id} method during analytics migration", to: 'sriram.muralishankar@freshworks.com', cc: ['amala.ray@freshworks.com'], subject: "401 status code received for Account ID - #{account.id} method during analytics migration"}).deliver_custom
    end
    [response_body, response_code]
  end

  def get_widgets_data(get_api_req_body, edit_api_req_body, text_new_col_mapping_fields)
    get_final_res, edit_final_res = [], []

    get_api_req_body = get_api_req_body.each_slice(3).to_a
    edit_api_req_body = edit_api_req_body.each_slice(3).to_a
    text_new_col_mapping_fields = text_new_col_mapping_fields.each_slice(3).to_a
    acc_restart_key = migration_const_obj.account_restart_key % { account_id: account.id }
    current_set = BaseRedis.smembers(acc_restart_key).map(&:to_i)
    get_api_req_body.each_with_index do |request_body, indx|
      next if (current_set & text_new_col_mapping_fields[indx].map(&:id)).present?
      (@break_script_execution = true) and break if $redis_others.get(migration_const_obj.stop_execution_key).presence.to_i == -1
      account_logs << "Get Api Req body size is #{request_body.size} and req body for account - #{account.id} is #{request_body}"
      get_api_res, get_response_code = make_api_call(request_body, { req_type: :get, url: api_endpoint })
      get_final_res << get_api_res
      skipped_err_or_success_get_res = SKIPPED_ERR_AND_SUCCESS_CODES.include?(get_response_code)
      zero_widget_get_response = !perform_edit_api?(get_api_res) && SUCCESS_CODES.include?(get_response_code)

      if !skipped_err_or_success_get_res || zero_widget_get_response # proceed to edit when it is time out
        if zero_widget_get_response
          sync_fields = text_new_col_mapping_fields[indx] || []
          resync_field_payload(sync_fields)
          BaseRedis.sadd(acc_restart_key, sync_fields.map(&:id))
          current_set.concat(sync_fields.map(&:id))
        else
          account_logs << "Field resync is skipped for fields #{text_new_col_mapping_fields[indx]&.map(&:name)} for account - #{account.id}"
        end
        edit_final_res << {}
        next
      end
      if skipped_err_or_success_get_res
        account_logs << "Edit Api Req body size is #{edit_api_req_body[indx].size} and req body for account - #{account.id} is #{edit_api_req_body[indx]}"
        edit_api_res, edit_response_code = make_api_call(edit_api_req_body[indx], { req_type: :post, url: api_endpoint('EDIT') })
        edit_final_res << edit_api_res
        if SKIPPED_ERR_AND_SUCCESS_CODES.include?(edit_response_code)
          sync_fields = text_new_col_mapping_fields[indx] || []
          resync_field_payload(sync_fields)
          BaseRedis.sadd(acc_restart_key, sync_fields.map(&:id))
          current_set.concat(sync_fields.map(&:id))
        else
          account_logs << "Field resync is skipped for fields #{text_new_col_mapping_fields[indx]&.map(&:name)} for account - #{account.id}"
        end
      end
    end
    account_logs << "Total Get Api response of account - #{account.id} is #{get_final_res.inspect}"
    account_logs << "Total Edit Api response of account - #{account.id} is #{edit_final_res.inspect}"
    [get_final_res, edit_final_res]
  end

  def resync_field_payload(text_fields)
    central_options = { payload_type: 'ticket_field_sync', meta: 'fs_full_resync', re_sync: true }
    text_fields.each do |field|
      begin
        central_properties = field.collect_properties_v2(central_options)
        col_name = field.field_type.eql?('custom_text') ? field.prefered_ff_col : field.column_name
        central_properties[:central_properties][:column_name] = col_name
        account_logs << "Account Id - #{account.id} - Field ID - #{field.id} - Field Type - #{field.field_type} - Column Name - #{col_name}"
        central_properties[:event_uuid] = UUIDTools::UUID.timestamp_create.hexdigest
        payload = { params: central_properties, version: 2 }
        payload[:params].deep_symbolize_keys!
        central_obj = FreshpipeServices::PushToCentral.new(:central_v2)
        central_obj.build_payload(payload[:params])
        central_obj.payload[:skip_payload_building] = true
        res = central_obj.make_request
        account_logs << "central response for account id #{account.id} is #{res.inspect}"
      rescue => err
        account_logs << "Error while pushing to central for account - #{account.id} and field #{field.id} - #{err.inspect} - #{err.backtrace[0..5]}"
      end
    end
    account_logs << "Field resync is done for fields #{text_fields.map(&:name)} for account - #{account.id}"
  end

  def enable_flags
    acc_restart_key = migration_const_obj.account_restart_key % { account_id: account.id }
    BaseRedis.remove_key(acc_restart_key)
    $redis_others.sadd(migration_const_obj.account_redis_key, account.id)
  end

  def retrieve_widgets_data
    begin
      text_new_col_mapping_fields = account.ticket_fields_only.all_custom_fields.each_with_object([]) do |field, arr|
        arr << field if field.try(:text_field?)
      end
      if text_new_col_mapping_fields.blank?
        enable_flags
        return
      end
      Rails.logger.info("Get/Edit API started for account id - #{account.id} - Script #{migration_const_obj.script_no} - Pod - #{migration_const_obj.pod_name}")
      field_mapping_hash, edit_api_req_body, get_api_req_body = {}, [], []
      text_new_col_mapping_fields.each do |field|
        old_col = field.vir_to_ffs_col(field.prefered_ff_col)
        new_col = field.prefered_ff_col
        field_mapping_hash[old_col] = new_col
      end
      field_mapping_hash.each do |old_col, new_col|
        edit_api_req_body << { 'account_id' => account.id, 'module_name' => 'helpdesk_ticket', 'from_attribute_name' => old_col, 'to_attribute_name' => new_col, 'from_attribute_type' => 'DIRECT', 'to_attribute_type' => 'DIRECT' }
        get_api_req_body << { 'account_id' => account.id, 'module_name' => 'helpdesk_ticket', 'attribute_name' => old_col, 'attribute_type' => 'DIRECT' }
      end
      account_logs << "Field names are #{text_new_col_mapping_fields.map(&:name)}"
      get_final_res, edit_final_res = get_widgets_data(get_api_req_body, edit_api_req_body, text_new_col_mapping_fields) # get/edit api
      return break_script_execution if break_script_execution
      compare_responses(get_final_res, edit_final_res)
      write_to_csv(get_final_res, edit_final_res, { text_fields_count: field_mapping_hash.size })
      enable_flags
      false
    rescue => e
      account_logs << "Error occurred while updating widgets data for #{account.id} - #{e.message} - #{e.backtrace[0..5]}"
    ensure
      write_to_file
      logs_str = "******************\n Logs for account id - #{account.id}\n#{account_logs.join("\n")} ******************\n"
      Rails.logger.info(logs_str)
    end
  end

  private

  def construct_roles_payload(user)
    begin
      super(user)
    rescue => err
      account_logs << "Error in construct_roles_payload method #{err.inspect} - #{err.backtrace[0..5]}"
      {'global' => 'Manage', 'module' => { 'Software' => 'None', 'Purchase Orders' => 'Manage', 'Contracts' => 'Manage', 'Virtual Agent' => 'Manage', 'Orchestration Transactions' => 'Manage', 'Alerts' => 'Manage', 'Timesheet' => 'Manage', 'Departments' => 'Manage', 'Groups' => 'Manage', 'Users' => 'Manage', 'Tasks' => 'Manage', 'Assets' => 'Manage', 'Releases' => 'Manage', 'Changes' => 'Manage', 'Problems' => 'Manage', 'Tickets' => 'Manage' }}
    end
  end
end
# :nocov:
