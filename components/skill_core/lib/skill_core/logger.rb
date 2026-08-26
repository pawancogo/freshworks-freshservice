# frozen_string_literal: true
module SkillCore
  class Logger
    class << self
      def log_error(exception:, tag: 'ROUTE-IQ-SKILL', description: 'Route-Iq-Skill service error for', current_account_id:)
        NewRelic::Agent.notice_error(exception, { description: "#{description} #{current_account_id}" })
        ::TaggedLogWriter.error(tag: tag, msg: "#{description} - #{current_account_id} #{exception.message} #{exception.backtrace.join("\n")}")
      end
    end
  end
end
