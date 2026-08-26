# frozen_string_literal: true
class Fcm::Error
  FCM_ERROR = 'FCM_REQUEST_FAILED'

  class << self
    def log(error_info, exception = nil)
      Rails.logger.error "INFO=#{error_info.inspect}"
      Rails.logger.error "EXP=#{exception.message}\n#{exception.backtrace.try(:join, '\n')}" if exception.present?
    end
  end
end
