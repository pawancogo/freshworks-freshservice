# frozen_string_literal: true
class Ticket::ArchivalSearchMigrationWorker < BaseWorker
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
    batch_size = mig_args[:batch_size] || 500
    batch_start_id = mig_args[:batch_start_id]
    batch_finish_id = mig_args[:batch_finish_id]
    updated_at = mig_args[:updated_at]
    obj = SearchMigratorForTicketNotesAndRI.new(account_ids, script_no, split_no, document, pod_name, cc_mails, limit_for_worker, count_write, batch_size, batch_start_id, batch_finish_id, updated_at)
    obj.migrate_accounts
  end
end

class SearchMigratorForTicketNotesAndRI
  attr_accessor :account_ids, :break_script_execution, :count, :failed_hash, :script_no, :split_no, :doc, :pod_name, :limit_reached, :cc_mails, :limit_for_worker, :count_write, :batch_size, :batch_start_id, :batch_finish_id
  SLEEP = 3

  def initialize(account_ids, script_no, split_no, document, pod_name, cc_mails, limit_for_worker, count_write, batch_size, batch_start_id, batch_finish_id, updated_at)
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
    @batch_size = batch_size
    @batch_start_id = batch_start_id
    @batch_finish_id = batch_finish_id
    @updated_time = updated_at || updated_time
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
    '2024-07-15T00:00:00Z'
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
    Rails.logger.info "Migrated Accounts: script-#{script_no}, split-#{split_no}, accounts-#{migrated_accounts}"
    non_migrated_accounts = account_ids - migrated_accounts
    Rails.logger.info "Non Migrated Accounts: script-#{script_no}, split-#{split_no}, accounts-#{non_migrated_accounts}"
    send_email(migrated_accounts, non_migrated_accounts, start_time, end_time)
    $redis_others.del(account_redis_key)
  end

  private

  def send_email(migrated_accounts, non_migrated_accounts, start_time, end_time)
    subject = "search migration #{doc} #{pod_name} #script#{script_no} #split#{split_no}"
    content = "Start time #{start_time}, End time #{end_time} \nMigrated Accounts : #{migrated_accounts}. \n Non Migrated Accounts : #{non_migrated_accounts}. \n failed_rec_data: #{@failed_hash}. worker_limit_reached: #{@limit_reached}"
    Rails.logger.info content
    all_cc_entries = ['aravind.sivanandam@freshworks.com']
    all_cc_entries = all_cc_entries | cc_mails if cc_mails
    CustomMailer.post(to: 'amala.ray@freshworks.com', cc: all_cc_entries, subject: subject, content: content).deliver_custom
  end

  def migrate_single_account(account_id)
    doc_redis_key = document_redis_key(account_id)
    Rails.logger.info("Search migration resync - #{doc} #{pod_name} pod, script-#{script_no}, split-#{split_no}, - acc_id- #{account_id}")
    begin
      Sharding.select_shard_of(account_id) do
        Sharding.run_on_replica do
          begin
            account = Account.find(account_id).make_current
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
      if doc == 'ARCHIVED_RI'
        process_archived_ris(account_id, start_id, doc_redis_key)
      elsif doc == 'ARCHIVED_NOTE'
        process_archived_notes(account_id, start_id, doc_redis_key)
      end
      $redis_others.srem(Redis::RedisKeys::COUNT_CLUSTER_MIGRATION_IN_PROGRESS, account_id)
    rescue => e
      Rails.logger.info "Exception for #{account_id} is #{e.message}"
    end
  end

  def process_archived_ris(account_id, start_id, doc_redis_key)
    account = Account.current
    current_ri_id = start_id
    account.requested_catalog_items.joins(:archived_service_request).where(
      "ticket_archived_data.archived_at > '#{@updated_time}'"
    ).find_in_batches(
      batch_size: batch_size, start: start_id) do |ri_batch|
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

  def process_archived_notes(account_id, start_id, doc_redis_key)
    account = Account.current
    current_note_id = start_id
    account.notes.where(
      "source != 4 and notable_type = 'Helpdesk::ArchivedDB::Ticket'"
    ).find_in_batches(batch_size: batch_size, start: start_id) do |note_batch|
      note_batch.each do |note|
        @count += 1
        send_to_search_service(note, account_id, 'notearchived')
        current_note_id = note.id
        break if break_script_execution
      end
      sleep_val = ($redis_others.get(stop_execution_key).presence || SLEEP).to_i
      sleep(sleep_val) if sleep_val > 0
      $redis_others.set(doc_redis_key, current_note_id)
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
    sleep_val = ($redis_others.get(stop_execution_key).presence || SLEEP).to_i
    @break_script_execution = true if sleep_val.to_i == -1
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
end
