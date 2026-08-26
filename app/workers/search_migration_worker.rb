# frozen_string_literal: true
class SearchMigrationWorker < BaseWorker
  include Redis::RedisKeys
  sidekiq_options queue: :adhoc_backend_migration

  def perform(mig_args)
    account_ids = mig_args[:account_ids]
    script_no = mig_args[:script_no]
    split_no = mig_args[:split_no]
    document = mig_args[:document] || 'TICKET'
    pod_name = mig_args[:pod_name] || 'US'
    cc_mails = mig_args[:cc_mails]
    limit_for_worker = mig_args[:limit_for_worker] || 50000
    count_write = mig_args[:count_write]
    rpm_limit = mig_args[:rpm_limit] || 500
    batch_start_id = mig_args[:batch_start_id]
    batch_finish_id = mig_args[:batch_finish_id]
    updated_at = mig_args[:updated_at]
    central_properties_options = mig_args[:central_properties_options].deep_symbolize_keys
    obj = SearchMigrationTicket.new(account_ids, script_no, split_no, document, pod_name, cc_mails, limit_for_worker, count_write, rpm_limit, batch_start_id, batch_finish_id, updated_at, central_properties_options)
    obj.migrate_accounts
  end
end

class SearchMigrationTicket
  attr_accessor :account_ids, :break_script_execution, :count, :failed_hash, :script_no, :split_no, :doc, :pod_name, :limit_reached, :cc_mails, :limit_for_worker, :count_write, :rpm_limit, :batch_start_id, :batch_finish_id, :central_properties_options
  SLEEP = 0
  BATCH_SIZE = 500

  def initialize(account_ids, script_no, split_no, document, pod_name, cc_mails, limit_for_worker, count_write, rpm_limit, batch_start_id, batch_finish_id, updated_at, central_properties_options)
    @account_ids = account_ids
    @script_no = script_no
    @split_no = split_no
    @doc = document
    @pod_name = pod_name
    @cc_mails = cc_mails
    @limit_for_worker = limit_for_worker
    @limit_reached = false
    @break_script_execution = false
    @count = 0
    @failed_hash = {}
    @count_write = count_write
    @rpm_limit = rpm_limit
    @batch_start_id = batch_start_id
    @batch_finish_id = batch_finish_id
    @updated_time = updated_at || updated_time
    @central_properties_options = central_properties_options || {}
  end

  def document_redis_key(account_id)
    "SEARCH_#{@doc}_ID_#{@pod_name}:#{@script_no}:#{@split_no}:#{account_id}"
  end

  def account_redis_key
    @account_redis_key ||= "search_#{@doc.downcase}_account_sync_#{@pod_name.downcase}_#{@script_no}_#{@split_no}".to_sym
  end

  def stop_execution_key
    @stop_execution_key ||= "STOP_SEARCH_SYNC_EXE_#{@doc}:#{@pod_name}:#{@script_no}:#{@split_no}"
  end

  def updated_time
    if @pod_name == 'US'
      '2022-08-25T00:00:00Z'
    elsif @pod_name == 'AU'
      '2022-08-18T00:00:00Z'
    else # for IND & EUC
      '2022-09-03T00:00:00Z'
    end
  end

  def migrate_accounts
    start_time = Time.current
    account_ids.each do |account_id|
      break if break_script_execution
      migrate_single_account(account_id)
    end
    end_time = Time.current
    Rails.logger.info "Execution intercepted: doc- #{doc}, pod-#{pod_name}, script-#{script_no}, split-#{split_no}" if break_script_execution
    migrated_accounts = $redis_others.smembers(account_redis_key).map(&:to_i)
    enable_search_new_arch(migrated_accounts) unless count_write
    Rails.logger.info "Migrated Accounts: script-#{script_no}, split-#{split_no}, accounts-#{migrated_accounts}"
    non_migrated_accounts = account_ids - migrated_accounts
    Rails.logger.info "Non Migrated Accounts: script-#{script_no}, split-#{split_no}, accounts-#{non_migrated_accounts}"
    send_email(migrated_accounts, non_migrated_accounts, start_time, end_time)
    $redis_others.del(account_redis_key)

    return unless limit_reached && non_migrated_accounts.size > 0
    args = {}
    args[:account_ids] = non_migrated_accounts
    args[:script_no] = script_no
    args[:split_no] = split_no
    args[:document] = doc
    args[:pod_name] = pod_name
    args[:cc_mails] = cc_mails
    args[:limit_for_worker] = limit_for_worker
    args[:count_write] = count_write
    args[:rpm_limit] = rpm_limit
    args[:batch_start_id] = batch_start_id
    args[:batch_finish_id] = batch_finish_id
    args[:updated_at] = updated_time
    GlobalSidekiqWorker.enqueue(SearchMigrationWorker, args)
  end

  private

  def enable_search_new_arch(migrated_accounts)
    migrated_accounts.each do |account_id|
      Sharding.select_shard_of(account_id) do
        begin
          Account.fetch_by_id(account_id).make_current
        rescue ActiveRecord::RecordNotFound, DomainNotReady => acc_err
          Rails.logger.info "Error occurred in Acc ID - #{account_id} - #{acc_err}"
        ensure
          Account.reset_current
        end
      end
    end
  end

  def send_email(migrated_accounts, non_migrated_accounts, start_time, end_time)
    subject = "search migration #{doc} #{pod_name} #script#{script_no} #split#{split_no}"
    content = "Start time #{start_time}, End time #{end_time} \nMigrated Accounts : #{migrated_accounts}. \n Non Migrated Accounts : #{non_migrated_accounts}. \n failed_rec_data: #{@failed_hash}. worker_limit_reached: #{@limit_reached}"
    Rails.logger.info content
    all_cc_entries = ['vijayaraj.ramasubbu@freshworks.com']
    all_cc_entries = all_cc_entries | cc_mails if cc_mails
    CustomMailer.post(to: 'vaitheeswari.venkatesan@freshworks.com', cc: all_cc_entries, subject: subject, content: content).deliver_custom
  end

  def migrate_single_account(account_id)
    doc_redis_key = document_redis_key(account_id)
    Rails.logger.info("Search migration resync - #{doc} #{pod_name} pod, script-#{script_no}, split-#{split_no}, - acc_id- #{account_id}")
    begin
      Sharding.select_shard_of(account_id) do
        Sharding.run_on_replica do
          begin
            account = Account.fetch_by_id(account_id).make_current
            break if $redis_others.sismember(account_redis_key, account.id)
            write_to_search(account_id)
            $redis_others.sadd(account_redis_key, account.id) && $redis_others.del(doc_redis_key) unless break_script_execution
          rescue => e
            Rails.logger.info "Exception occurred - #{e.inspect} for account_id - #{account_id}"
          ensure
            Rails.logger.info "Account id -> #{account_id}, Value -> #{doc_redis_key}" if break_script_execution
            $redis_others.expire(doc_redis_key, 60 * 60 * 24 * 5) # setting expiry to 5 days
            Account.reset_current
          end
        end
      end
    rescue ActiveRecord::RecordNotFound
      Rails.logger.info "Acc ID - #{account_id} not found in shard mapping"
    rescue DomainNotReady
      Rails.logger.info "Acc ID - #{account_id} DomainNotReady"
    end
  end

  def write_to_search(account_id)
    begin
      $redis_others.sadd(Redis::RedisKeys::COUNT_CLUSTER_MIGRATION_IN_PROGRESS, account_id)
      doc_redis_key = document_redis_key(account_id)
      start_id = ($redis_others.get(doc_redis_key) || batch_start_id).to_i
      if doc == 'TICKET'
        process_tickets(account_id, start_id, doc_redis_key)
      elsif doc == 'RI'
        process_ris(account_id, start_id, doc_redis_key)
      elsif doc == 'NOTE'
        process_notes(account_id, start_id, doc_redis_key)
      elsif doc == 'ARCHIVED_RI'
        process_archived_ris(account_id, start_id, doc_redis_key)
      elsif doc == 'ARCHIVED_NOTE'
        process_archived_notes(account_id, start_id, doc_redis_key)
      elsif doc == 'RELEASE' || doc == 'CHANGE'
        process_itil(account_id, start_id, doc_redis_key)
      elsif doc == 'CONFIG_ITEM'
        process_config_item(account_id, start_id, doc_redis_key)
      elsif doc == 'LOCATION'
        process_location(account_id, start_id, doc_redis_key)
      end
      $redis_others.srem(Redis::RedisKeys::COUNT_CLUSTER_MIGRATION_IN_PROGRESS, account_id)
    rescue => e
      Rails.logger.info "Exception for #{account_id} is #{e.message}"
    end
  end

  def process_itil(account_id, start_id, doc_redis_key)
    account = Account.current
    start_id = nil if start_id.eql?(0)
    current_item_id = start_id
    @batch_count, @batch_start_time = [0, Time.zone.now]
    module_name = Itil::ApiItilConstants::PARENT_MAPPING[doc] # op: itil_changes | releases
    account.safe_send(module_name).includes(itil_count_write_includes).find_in_batches(batch_size: BATCH_SIZE, start: start_id, finish: batch_finish_id) do |itil_batch|
      itil_batch.each do |item|
        @count += 1
        @batch_count += 1
        send_to_search_service(item, account_id)
        current_item_id = item.id
        break if break_script_execution
        reset_batch if rpm_limit == @batch_count
      end
      $redis_others.set(doc_redis_key, current_item_id)
      break if break_script_execution
    end
  end

  def itil_count_write_includes
    include_array = [:itil_module_status, :watchers, :requester, :department, :group, :additional_data, :custom_field, :config_items, "#{doc.downcase.singularize}_state".to_sym]
    include_array << [{ requester: [:departments, :requester_groups] }, :cmdb_impacted_service_requests, :multi_select_values] if doc == 'CHANGE'
    include_array
  end

  def process_tickets(account_id, start_id, doc_redis_key)
    account = Account.current
    start_id = nil if start_id.eql?(0)
    current_ticket_id = start_id
    includes_array = %i(ticket_states schema_less_ticket flexifield ticket_status tags subscriptions ticket_body itil_ticket multi_select_values attachments non_filterable_data)
    includes_array = count_write_includes if count_write
    @batch_count, @batch_start_time = [0, Time.zone.now]
    account.tickets.includes(includes_array).use_index(:primary).find_in_batches(batch_size: BATCH_SIZE, start: start_id, finish: batch_finish_id) do |ticket_batch|
      ticket_batch.each do |ticket|
        @count += 1
        @batch_count += 1
        send_to_search_service(ticket, account_id)
        current_ticket_id = ticket.id
        break if break_script_execution
        reset_batch if rpm_limit == @batch_count
      end
      $redis_others.set(doc_redis_key, current_ticket_id)
      break if break_script_execution
    end
  end

  def count_write_includes
    include_array = %i(ticket_states schema_less_ticket flexifield ticket_status tags subscriptions sharer_subscriptions itil_ticket multi_select_values ticket_responders ticket_additional_data requester config_items catalog_items cmdb_impacted_services applications department group)
    include_array << [{ requester: [:departments, :requester_groups] }]
    include_array
  end

  def reset_batch
    batch_time_taken = Time.zone.now - @batch_start_time
    sleep(60 - batch_time_taken) if batch_time_taken < 60 # To maintain rpm at account level
    @batch_count, @batch_start_time = [0, Time.zone.now]
  end

  def process_location(account_id, start_id, doc_redis_key)
    account = Account.current
    current_location_id = start_id
    account.cmdb_locations.find_in_batches(batch_size: BATCH_SIZE, start: start_id) do |location_batch|
      location_batch.each do |location|
        @count += 1
        send_to_search_service(location, account_id)
        current_location_id = location.id
        break if break_script_execution
      end
      $redis_others.set(doc_redis_key, current_location_id)
      break if break_script_execution
    end
  end

  def process_ris(account_id, start_id, doc_redis_key)
    account = Account.current
    current_ri_id = start_id
    account.requested_catalog_items.where("updated_at < '#{updated_time}'").includes([:requested_item_additional_value, :requested_item_value, :multi_select_value, :item]).find_in_batches(batch_size: BATCH_SIZE, start: start_id) do |ri_batch|
      ri_batch.each do |ri|
        @count += 1
        send_to_search_service(ri, account_id)
        current_ri_id = ri.id
        break if break_script_execution
      end
      $redis_others.set(doc_redis_key, current_ri_id)
      break if break_script_execution
    end
  end

  def process_archived_ris(account_id, start_id, doc_redis_key)
    account = Account.current
    current_ri_id = start_id
    account.requested_catalog_items.joins(:archived_service_request).where(
      "ticket_archived_data.archived_at > '#{@updated_time}'"
    ).includes([:requested_item_additional_value, :requested_item_value, :multi_select_value, :item]).find_in_batches(
      batch_size: BATCH_SIZE, start: start_id) do |ri_batch|
      ri_batch.each do |ri|
        @count += 1
        send_to_search_service(ri, account_id, 'riarchived')
        current_ri_id = ri.id
        break if break_script_execution
      end
      $redis_others.set(doc_redis_key, current_ri_id)
      break if break_script_execution
    end
  end

  def process_notes(account_id, start_id, doc_redis_key)
    account = Account.current
    current_note_id = start_id
    account.notes.where("updated_at < '#{updated_time}' and source != 4 and notable_type = 'Helpdesk::Ticket'").visible.includes([:attachments, :note_body]).find_in_batches(batch_size: BATCH_SIZE, start: start_id) do |note_batch|
      note_batch.each do |note|
        @count += 1
        send_to_search_service(note, account_id)
        current_note_id = note.id
        break if break_script_execution
      end
      $redis_others.set(doc_redis_key, current_note_id)
      break if break_script_execution
    end
  end

  def process_archived_notes(account_id, start_id, doc_redis_key)
    account = Account.current
    current_note_id = start_id
    account.notes.where(
      "source != 4 and notable_type = 'Helpdesk::ArchivedDB::Ticket'"
    ).visible.includes(
      [:attachments, :note_body]
    ).find_in_batches(batch_size: BATCH_SIZE, start: start_id) do |note_batch|
      note_batch.each do |note|
        @count += 1
        send_to_search_service(note, account_id, 'notearchived')
        current_note_id = note.id
        break if break_script_execution
      end
      $redis_others.set(doc_redis_key, current_note_id)
      break if break_script_execution
    end
  end

  def process_config_item(account_id, start_id, doc_redis_key)
    account = Account.current
    start_id = nil if start_id.eql?(0)
    current_item_id = start_id
    @batch_count, @batch_start_time = [0, Time.zone.now]
    include_array = [:ci_type, :cmdb_ci_level_0_field, :cmdb_ci_level_1_field, :cmdb_ci_level_2_field, :cmdb_components, :group, :user, :scan_agent]
    include_array << [ { ci_type: [ { ci_type_fields: [:nested_fields] } ] } ]
    account.config_items.includes(include_array).use_index(:primary)
           .find_in_batches(batch_size: BATCH_SIZE, start: start_id, finish: batch_finish_id) do |asset_batch|
      asset_batch.each do |asset|
        @count += 1
        @batch_count += 1
        push_item_to_central(account_id, asset)
        current_item_id = asset.id
        break if break_script_execution
        reset_batch if rpm_limit == @batch_count
      end
      $redis_others.set(doc_redis_key, current_item_id)
      break if break_script_execution
    end
  end

  def send_to_search_service(item, account_id, doc_type = nil)
    Rails.logger.info("Logger to verify search migration RPM - #{doc} #{pod_name} pod, script-#{script_no}, split-#{split_no}, - acc_id- #{account_id}")
    # using doc_type if present in args
    if doc_type.blank?
      doc_type = count_write ? (::Dashboard::Constants::COUNT_DOCUMENTS_BY_MODEL[item.class.to_s] || item.class.to_s.demodulize.downcase) : item.class.to_s.demodulize.downcase
    end

    begin
      items_count_json = (count_write && item.respond_to?(:to_search_count_es_json)) ? item.to_search_count_es_json : item.to_esv2_json
      uuid = UUIDTools::UUID.timestamp_create.hexdigest
      version = ((Time.zone.now - 5.minutes).to_f * 1000000).ceil
      payload = { payload: items_count_json, version: version }
      payload.merge!(parent_id: item.service_request_id) if doc_type.eql?('requesteditem') || doc_type.eql?('riarchived')
      payload.merge!(parent_id: item.notable_id) if doc_type.eql?('note') || doc_type.eql?('notearchived')
      write_request = SearchService::Request.new(write_path(doc_type, item.id, account_id), :post, uuid, payload.to_json, request_headers({'X-Request-Id' => uuid, 'X-Amzn-Trace-Id' => "Root=#{uuid}"}), account_id)
      response = write_request.response
      if response.code != 204 and response.code != 200
        Rails.logger.info 'Exception'
        raise StandardError.new("Write returned code #{response.response_object.response_body}")
      end
    rescue => e
      Rails.logger.info "retrying for account_id #{account_id} and model #{item.class} and id #{item.id} and #{e.message}"
      @failed_hash[account_id] ||= []
      @failed_hash[account_id] << {class: item.class.name, id: item.id}
    end
    return unless (count % BATCH_SIZE) == 0
    sleep_val = ($redis_others.get(stop_execution_key).presence || SLEEP).to_i
    sleep(sleep_val) if sleep_val > 0
    @break_script_execution = true if sleep_val.to_i == -1
    @break_script_execution = true && @limit_reached = true if count == @limit_for_worker
    Rails.logger.info "limit reached for script_no #{script_no} and split_no #{split_no} Time to trigger another worker" if count == @limit_for_worker
  end

  def write_path(document_name, id, account_id)
    SearchService::Constants::WRITE_PATH % { product_name: ES_V2_CONFIG[:product_name], account_id: account_id, document_name: document_name, id: id }
  end

  def request_headers(headers = {})
    {
      'Content-type' => 'application/json',
      'Content-Encoding' => 'gzip, deflate',
      'X-Auth-Token' => ES_V2_CONFIG[:auth_token],
      'User-Agent' => ''
    }.merge(headers)
  end

  def push_item_to_central(account_id, asset)
    Rails.logger.info("Logger to verify search migration RPM - #{doc} #{pod_name} pod, script-#{script_no}, split-#{split_no}, - acc_id- #{account_id}")
    begin
      central_properties = asset.collect_properties_v2(@central_properties_options)
      populate_necessary_params_and_push(central_properties, asset)
    rescue => e
      Rails.logger.info "retrying for account_id #{account_id} and model #{asset.class} and id #{asset.id} and #{e.message}"
      @failed_hash[account_id] ||= []
      @failed_hash[account_id] << {class: asset.class.name, id: asset.id}
    end
    return unless (count % BATCH_SIZE) == 0
    sleep_val = ($redis_others.get(stop_execution_key).presence || SLEEP).to_i
    sleep(sleep_val) if sleep_val > 0
    @break_script_execution = true if sleep_val.to_i == -1
    @break_script_execution = @limit_reached = true if count == @limit_for_worker
    check_infra_bottleneck(account_id)
    Rails.logger.info "limit reached for script_no #{script_no} and split_no #{split_no} Time to trigger another worker" if count == @limit_for_worker
  end

  def populate_necessary_params_and_push(params, asset)
    params[:event_uuid] = asset.event_uuid || asset.generate_event_id
    params[:event_info][:api_to_central] = true
    params[:accept] = false
    params[:mkp_accept] = false
    FreshpipeServices::PushToCentral.new(:central_v2).perform(params.deep_symbolize_keys!)
  end

  def check_infra_bottleneck(account_id = Account.current&.id)
    shard_name = ShardMapping.lookup_with_account_id(account_id).shard_name
    return unless InfraAlertProcessor::ProcessRdsAlert.having_bottleneck?(shard_name)
    Rails.logger.info 'Search Migration stopped as infra bottleneck is observed'
    @break_script_execution = true
  end
end
