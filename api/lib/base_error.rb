class BaseError
  attr_accessor :message

  def initialize(value, params_hash = {})
    begin
      message = retrieve_message(params_hash[:prepend_msg]) + retrieve_message(value) + retrieve_message(params_hash[:append_msg])
      @message = message % params_hash
    rescue => e
      Rails.logger.error("Error while parsing error message, value: #{value}, params_hash: #{params_hash}, Error: #{e.message}")
      NewRelic::Agent.notice_error(e, { api_v2_failure: true })
      @message = I18n.t("application_errors.bad_request")
    end
  end

  def retrieve_message(value)
    if !value.nil? && ErrorConstants::ERROR_MESSAGES.key?(value) 
      ErrorConstants::ERROR_MESSAGES[value].to_s 
    else
      ( (value.is_a?(String) && value =~ /^\^/) ? value.to_s.delete('^') : value.to_s )
    end
  end
end
