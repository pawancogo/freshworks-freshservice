# frozen_string_literal: true
class WorkspaceDataMigrationWorker < BaseWorker
  include DataMigrationConstants
  include Export::Util

  sidekiq_options queue: :ticketExportQueue, retry: 0, backtrace: true, termination_period: Export::Util::EXPORT_DEFAULT_TERMINATION # 259200 sec

  def perform(args)
    Current::MigrationQueue.enable_migration_queue!
    begin
      configure_params(args)
      data_migration = "Workspace::#{@module.capitalize}DataMigration".constantize.new(args)
      max_limit = get_max_limit
      total_records = data_migration.total_records
      # handled the same in ui, this is for edge case
      if total_records > max_limit
        error_code = 'WS::Mig::LIMIT_EXCEEDED'
        error_message = "[WS::Mig] class=WorkspaceDataMigrationWorker, account_id=#{Account.current.id}, message=Data migration failed with limit exceeded, total: #{total_records}, max: #{max_limit}"
        mark_failure(error_code, error_message)
        Rails.logger.error "[WS::Mig] error_code=#{error_code}, error_message=#{error_message}"
        return
      end
      # task will not have data export, only migration could be done.
      if args[:module].eql?('task')
        SidekiqWorker.enqueue(WorkspaceDataMigrationHandler, args)
      else
        data_export = export_data(args)
        if data_export.last_error.nil?
          SidekiqWorker.enqueue(WorkspaceDataMigrationHandler, args)
        else
          Rails.logger.error "[WS::Mig] class=WorkspaceDataMigrationWorker::export_data,error_code=WS::Mig::EXPORT_ERROR, error_message = Error while exporting #{args[:module]} for backup - export id:#{data_export.id} e:#{data_export.last_error.to_s}"
          export_failure(data_export.id, data_export.last_error)
        end
      end
    rescue => e
      error_code = 'WS::Mig::GENERIC_ERROR'
      error_message = "[WS::Mig] class=WorkspaceDataMigrationWorker::#{e.class}, account_id=#{Account.current.id}, message=Error while performing #{args[:module]} data movement exception=#{e.to_s}, backtrace=#backtrace=#{e.backtrace.first}"
      Rails.logger.error "[WS::Mig] error_code=#{error_code}, error_message=#{error_message}, #{e.backtrace}"
      mark_failure(error_code, error_message)
    end
  end

  private

  def get_max_limit
    max_limit_key = redis_key(MAX_RECORD_LIMIT_KEY)
    BaseRedis.key_exists?(max_limit_key) ? BaseRedis.get_key(max_limit_key).to_i : DEFAULT_RECORD_LIMIT
  end

  def configure_params(args)
    set_current_user(args)
    @module = args[:module]
    @data_mig_record = Account.current.data_migrations.find(args[:data_migration_id])
    @source_workspace = Account.current.workspaces.visible.find_by(display_id: args[:source_workspace_id])
  end

  def redis_key(key)
    Redis::RedisKeys.key(:workspace_data_migration, key)
  end

  def export_data(args)
    start_time = Time.zone.now
    params = construct_export_params(args)
    worker = Helpdesk::TicketsExportWorker.new(params)
    worker.perform
    time_taken = (Time.zone.now - start_time)
    Rails.logger.error "[WS_Mig]:: Data migration ticket export done for acc: #{Account.current.id}, time: #{time_taken}"
    worker.data_export
  end

  def construct_export_params(args)
    params = {
        format: 'csv',
        ticket_state_filter: 'created_at',
        date_filter: filter_days,
        data_hash: args[:filter],
        skip_fields_check: true,
        portal_url: Account.current.host,
        current_user_id: User.current.id,
        workspace_migration: true
    }

    params = set_date_filter(params)
    params = add_all_fields(params)
    params
  end

  def set_date_filter(params)
    params[:start_date] = params[:date_filter].to_i.days.ago.beginning_of_day.to_s
    params[:end_date] = Time.zone.now.end_of_day.to_s
    params
  end

  def add_all_fields(params)
    fields = @source_workspace.ticket_fields
    ticket_custom_fields = fields.all_custom_fields
    nested_fields = @source_workspace.nested_fields_from_cache
    ticket_custom_fields += nested_fields.flat_map(&:nested_fields)
    params[:custom_fields] = format_fields(ticket_custom_fields)
    export_fields = format_fields(fields - ticket_custom_fields)
    export_fields['display_id'] = 'Ticket Id'
    export_fields.merge!(EXPORT_CONSTANT_FIELDS)
    params[:export_fields] = export_fields
    name_mapping = ::Ticket::TicketsValidationHelper.name_mapping(fields)
    ParamsHelper.modify_custom_fields(params[:custom_fields], name_mapping.invert)
    params[:export_fields].merge!(params[:custom_fields])
    params
  end

  def format_fields(fields)
    formatted_fields = {}
    fields.each do |field|
      name = EXPORT_FIELD_ALIAS[field.name] || field.field_display_name
      formatted_fields[name] = field.label unless EXPORT_TICKET_EXCLUDED_FIELDS.include? field.field_type
    end
    formatted_fields
  end

  def mark_failure(error_code = 'WS::Mig::Worker::StandardError', error_message = 'Data migration terminated due to an unidentified system error')
    Rails.logger.error("[WS_Mig] WS_HAYSTACK_ALERT=migration_failure, error_code: #{error_code}, data_migration_record_id: #{@data_mig_record.id}, message: #{error_message}")
    error_details = { code: error_code.to_s, message: error_message.to_s }.compact
    @data_mig_record.update(status: MIGRATION_STATUS[:failed], error_details: error_details.to_json)
    DataMigrationStatus.fetch&.error
  end

  def export_failure(data_export_id, last_error)
    error_code = 'WS::Mig::EXPORT_ERROR'
    error_message = "[WS::Mig] class=WorkspaceDataMigrationWorker::export_data#{last_error.class}::ExportFailure, account_id=#{Account.current.id}, message=Error while exporting for backup - export id: #{data_export_id}, exception=#{last_error.to_s}"
    Rails.logger.error "[WS::Mig] error_code=#{error_code}, error_message=#{error_message}"
    mark_failure(error_code, error_message)
    DataMigrationMailer.data_migration_failure.deliver_custom
  end

  def filter_days
    least_date = permissible_tickets.first&.created_at
    (Time.zone.today - least_date.to_date).round
  end

  def permissible_tickets
    Account.current.tickets.permissible(User.current).order(:created_at)
  end
end
