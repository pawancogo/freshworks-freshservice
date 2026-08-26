# frozen_string_literal: true
# rubocop:disable all
class MigrationService::AccountService

  include MigrationService::Utils::TraceInRedis

  ERROR_SUBJECT = '[WSToolsMigration] [%{account_id}] [%{phase}] Error Notification'
  ERROR_CONTENT = <<~CONTENT_TEMPLATE
    Error Details

    [account_id]
    %{account_id}

    [exception_message]
    %{message}

    [exception_trace]

    %{trace}
  CONTENT_TEMPLATE

  def initialize(account, migration_trace_key, **options)
    @account = account.make_current
    ActsAsTenant.current_tenant = @account
    @trace_key = migration_trace_key % {account_id: account.id}
    @skip_notifications = options[:skip_notifications].present?
  end


  def perform(steps = [])
    begin
    last_step = get_trace
    steps = last_step.present? ? steps[steps.find_index(last_step.constantize)..-1] : steps

    steps.each do |step|
      MigrationService::AccountService.log('STEP_START', 'Migration', step.name)
      set_trace(step.name)
      step.new(@account).perform
      MigrationService::AccountService.log('STEP_END', 'Migration', step.name)
    end

    clear_trace
    rescue => e
      MigrationService::AccountService.log("message: #{exception.message}", get_trace, 'Exception')
      MigrationService::AccountService.log("backtrace: #{exception.backtrace.to_json}", get_trace, 'Exception')
      notify_exception(exception, @trace_key)
      false
    end
  end

  def notify_exception(exception, phase)
    begin
      hex = SecureRandom.hex
      MigrationService::AccountService.log(hex, 'Tracker')

      return if @skip_notifications.present?

      subject = ERROR_SUBJECT % {account_id: @account.id, phase: phase}
      content = ERROR_CONTENT % {account_id: @account.id, message: "tracker: #{hex}; content: #{exception.message}", trace: exception.backtrace.to_json}
      DevNotification.publish(SNS['workspace_account_migration'], subject, content)
    rescue => e
      MigrationService::AccountService.log("message: #{e.message}", get_trace, 'Exception')
      MigrationService::AccountService.log("backtrace: #{e.backtrace.to_json}", get_trace, 'Exception')
      false
    end
  end

  def self.log(message, *additional_tags)
    tags = [self.name, Account.current.try(:id)]
    tags << @trace_key if @trace_key.present?
    tags.concat(additional_tags)
    Rails.logger.tagged(*tags) do
      Rails.logger.info(message)
    end
  end

  def trace_key
    @trace_key
  end
end
# rubocop:enable all
