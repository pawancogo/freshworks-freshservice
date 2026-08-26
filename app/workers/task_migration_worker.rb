class TaskMigrationWorker < BaseWorker
  sidekiq_options queue: :adhoc_backend_migration
  def perform(job_args = {})
    job_args.deep_symbolize_keys!
    TaskAccountsMigrator.new(job_args).migrate_tasks
  end
end
# GlobalSidekiqWorker.enqueue(TaskMigrationWorker, {execution_type: :run_on_all_shards, region: :US, script_no: 1})
# GlobalSidekiqWorker.enqueue(TaskMigrationWorker, {execution_type: :run_on_specific_shards, shards: ['shard_1', 'shard_2'], region: :US, script_no: 1})
# GlobalSidekiqWorker.enqueue(TaskMigrationWorker, {execution_type: :run_on_specific_accounts, accounts: [1, 2, 3], region: :US, script_no: 1})

class TaskAccountsMigrator
  attr_accessor :region, :script_no, :stop_key, :acc_tcs_migration_key, :account_count,
    :tasks_restart_key, :execution_type, :accounts, :shards, :stop_execution, :skip_status_choice_migration,
    :limit_for_worker, :limit_reached
  def initialize(args = {})
    @region = args[:region] || :US
    @script_no = args[:script_no] || 1
    @stop_key = "tasks_migration_stop_key_#{@region}_#{@script_no}"
    @acc_tcs_migration_key = "task_migrated_accounts_#{@region}_#{@script_no}"
    @tasks_restart_key = "tasks_restart_key_%{account_id}_#{@region}_#{@script_no}"
    @execution_type = args[:execution_type].to_sym
    @accounts = args[:accounts] || []
    @shards = args[:shards] || []
    @stop_execution = false
    @account_count = 0
    @skip_status_choice_migration = args[:skip_status_choice_migration] || false
    @limit_for_worker = args[:limit_for_worker] || 50000
    @limit_reached = false
    @processed_records_count = 0
  end

  def migrate_tasks
    if execution_type == :run_on_all_shards
      execute_on_all_shards
    elsif execution_type == :run_on_specific_shards
      execute_on_specific_shards
    else
      execute_on_specific_accounts
    end
    unless limit_reached
      $redis_others.del(acc_tcs_migration_key) unless stop_execution
      return
    end
    re_enqueue_worker
  end

  def execute_on_all_shards
    Sharding.run_on_all_shards do |shard_name|
      Rails.logger.info("Current shard is #{shard_name}")
      Sharding.run_on_replica do
        AccountIterator.each do |account|
          next if $redis_others.sismember(acc_tcs_migration_key, account.id)
          push_tasks_to_central(account)
          break if @stop_execution
        end
        break if @stop_execution
      end
      break if @stop_execution
    end
  end

  def execute_on_specific_shards
    shards.each do |shard_name|
      Rails.logger.info("Current shard is #{shard_name}")
      Sharding.run_on_shard(shard_name) do
        Sharding.run_on_replica do
          AccountIterator.each do |account|
            next if $redis_others.sismember(acc_tcs_migration_key, account.id)
            push_tasks_to_central(account)
            break if @stop_execution
          end
          break if @stop_execution
        end
        break if @stop_execution
      end
      break if @stop_execution
    end
  end

  def execute_on_specific_accounts
    accounts.each do |account_id|
      begin
        Sharding.select_shard_of(account_id) do
          Sharding.run_on_replica do
            Account.fetch_by_id(account_id).make_current
            next if $redis_others.sismember(acc_tcs_migration_key, Account.current.id)
            push_tasks_to_central(Account.current)
            break if @stop_execution
          end
          break if @stop_execution
        end
        break if @stop_execution
      rescue => err
        Rails.logger.info("Error occurred in TaskMigrationWorker - execute_on_specific_accounts - account_id #{account_id}, #{err.message} - #{err.backtrace[0..10]}") unless err.is_a?(ActiveRecord::RecordNotFound) || err.is_a?(DomainNotReady)
      end
    end
  end

  def push_tasks_to_central(account)
    restart_key = tasks_restart_key % {account_id: account.id}
    start_id = $redis_others.get(restart_key).to_i
    sleep(2) if ((@account_count += 1) % 100) == 0
    central_options = {payload_type: 'task_migrate', meta: 'analytics_task_sync', re_sync: true}
    account.itil_tasks.where("taskable_type in ('Helpdesk::Ticket','Itil::Problem','Itil::Change','Itil::Release')").find_in_batches(start: start_id, batch_size: 500) do |group_of_tasks|
      group_of_tasks.each do |task|
        begin
          central_properties = task.collect_properties_v2(central_options)
          central_properties[:event_uuid] = UUIDTools::UUID.timestamp_create.hexdigest
          payload = { params: central_properties, version: 2 }
          payload[:params].deep_symbolize_keys!
          central_obj = FreshpipeServices::PushToCentral.new(:central_v2)
          central_obj.build_payload(payload[:params])
          central_obj.payload[:skip_payload_building] = true
          res = central_obj.make_request
          parsed_response = res.parsed_response
          @processed_records_count += 1
          Rails.logger.info("Logger to verify task migration RPM - region - #{@region}, script_no - #{@script_no}, account - #{account.id}, res_code - #{res.code}, pt - #{parsed_response['partition']}, offset - #{parsed_response['offset']}, topic - #{parsed_response['topic']}, processed_records_count - #{@processed_records_count}, limit_for_worker - #{limit_for_worker}")
        rescue => err
          Rails.logger.info("Error occurred while pushing payload for task - #{task.id}, account - #{account.id}, -> error #{err.inspect} -> backtrace #{err.backtrace}")
        end
        if @processed_records_count == limit_for_worker
          @stop_execution = true
          @limit_reached = true
          Rails.logger.info("Limit reached for TaskMigrationWorker - region - #{@region}, script_no - #{@script_no}. Triggering again")
          break
        end
      end
      break if @limit_reached
      $redis_others.set(restart_key, group_of_tasks.last.id) if group_of_tasks.present?
      stop_key_val = $redis_others.get(stop_key)
      ((@stop_execution = true) and break) if stop_key_val.eql?('-1')
      sleep((stop_key_val.presence || 2).to_i)
    end
    return if @stop_execution
    push_task_status_choices_to_central(account) unless @skip_status_choice_migration
    unless @stop_execution
      $redis_others.sadd(acc_tcs_migration_key, account.id)
      $redis_others.del(restart_key)
    end
  end

  def push_task_status_choices_to_central(account)
    [:ticket, :problem, :change, :release].each do |mod|
      begin
        choices = account.safe_send("#{mod}_task_form").active_fields.detect { |fld| fld.name == 'status' && !fld.custom }.choices
        choices.each do |status_ch|
          central_properties = status_ch.collect_properties_v2({payload_type: 'it_task_picklist_value_create'})
          central_properties[:event_uuid] = UUIDTools::UUID.timestamp_create.hexdigest
          payload = { params: central_properties, version: 2 }
          payload[:params].deep_symbolize_keys!
          central_obj = FreshpipeServices::PushToCentral.new(:central_v2)
          central_obj.build_payload(payload[:params])
          central_obj.payload[:skip_payload_building] = true
          res = central_obj.make_request
          parsed_response = res.parsed_response
          Rails.logger.info("Logger to verify task_status_choice migration RPM - region - #{@region}, script_no - #{@script_no}, account - #{account.id}, res_code - #{res.code}, pt - #{parsed_response['partition']}, offset - #{parsed_response['offset']}, topic - #{parsed_response['topic']}")
        end
      rescue => err
        Rails.logger.info("Error occurred while pushing payload for #{mod}_task_form, account - #{account.id}, -> error #{err.inspect} -> backtrace #{err.backtrace}")
      end
    end
  end

  def re_enqueue_worker
    job_args = {}
    job_args[:region] = region
    job_args[:script_no] = script_no
    job_args[:execution_type] = execution_type
    job_args[:accounts] = accounts if accounts.present?
    job_args[:shards] = shards if shards.present?
    job_args[:skip_status_choice_migration] = skip_status_choice_migration
    job_args[:limit_for_worker] = limit_for_worker
    GlobalSidekiqWorker.enqueue(TaskMigrationWorker, job_args)
  end
end
