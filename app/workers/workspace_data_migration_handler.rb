# frozen_string_literal: true
class WorkspaceDataMigrationHandler < BaseWorker
  include DataMigrationConstants
  include Helpdesk::Utils::LocaleMethods

  sidekiq_options queue: :ws_data_migration, retry: 0, backtrace: true

  def perform(args)
    begin
      configure_params(args)
      data_migration = "Workspace::#{@module.capitalize}DataMigration".constantize.new(args)
      data_migration.migrate
    rescue => e
      error_code = 'WS::Mig::Handler::GENERIC_ERROR'
      error_message = "[WS::Mig] class=WorkspaceDataMigrationHandler::#{e.class}, account_id=#{Account.current.id}, message = Error while performing ticket data movement exception=#{e.to_s}, backtrace=#{e.backtrace.first}"
      Rails.logger.error "[WS::Mig] error_code=#{error_code}, error_message=#{error_message} ,backtrace = #{e.backtrace}"
      mark_failure(error_code, error_message)
    end
  end

  private
  def mark_failure(error_code = 'WS::Mig::Handler::StandardError', error_message = 'Data migration terminated due to an unidentified system error')
    Rails.logger.error("[WS_Mig] WS_HAYSTACK_ALERT=migration_failure, error_code: #{error_code}, data_migration_record_id: #{@data_mig_record.id}, message: #{error_message}")
    error_details = { code: error_code.to_s, message: error_message.to_s }.compact
    @data_mig_record.update(status: MIGRATION_STATUS[:failed], error_details: error_details.to_json)
    DataMigrationStatus.fetch&.error
  end

  def configure_params(args)
    set_current_user(args)
    set_locale
    @module = args[:module]
    @data_mig_record = Account.current.data_migrations.find(args[:data_migration_id])
  end
end
