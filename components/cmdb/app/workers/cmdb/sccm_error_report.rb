# frozen_string_literal: true
class Cmdb::SccmErrorReport < BaseWorker
  sidekiq_options queue: :probe_reports
  SCCM_ERROR_TYPES = { 0 => 'configuration', 1 => 'authentication', 2 => 'json_structure', 3 => 'unknown' }

  def perform(args = {})
    @probe = Account.current.probes.find(args[:probe_id]) rescue nil
    log_error('SccmErrorReport', 'Given probe ID is invalid', args[:probe_id]) if @probe.nil?
    @errors = args[:errors].map(&:deep_symbolize_keys)
    log_error('SccmErrorReport', 'No error payload found', args[:probe_id]) if @errors.blank?
    process_error_payload if @probe.present? && @errors.present?
  end

  private

  def process_error_payload
    error_type = SCCM_ERROR_TYPES[@errors.first[:errorCode].to_i] # Payload will have errors of the same error type
    log_error('SCCM probe unknown error report', error_messages(error_type), @probe.id) if error_type != 'configuration' # error messages are not sent in the mail for other error types
    trigger_error_report(error_type, error_messages(error_type))
  end

  def trigger_error_report(error_type, error_messages)
    Cmdb::ProbeMailer.sccm_error_report(probe_mailer_options(error_type, error_messages)).deliver_custom
  end

  def log_error(error_subject, error_messages, probe_id)
    Rails.logger.error "#{ error_subject } for account: #{ Account.current.id }, probe: #{ probe_id }, errors: #{ error_messages }"
  end

  def error_messages(error_type)
    error_type.eql?('configuration') ? configuration_errors : @errors.map { |error| error[:errorMessage] }
  end

  def configuration_errors
    [].tap do |config_errors|
      @errors.each do |error|
        table = error[:table].presence || 'Configuration error'
        message = error[:errorMessage].presence || '--'
        config_errors.push({ table: table, message: message })
      end
    end
  end

  def probe_mailer_options(error_type, error_messages)
    options = {
                account: Account.current,
                probe: @probe,
                error_type: error_type
              }
    options[:errors] = error_messages if error_type.eql?('configuration')
    options
  end
end
