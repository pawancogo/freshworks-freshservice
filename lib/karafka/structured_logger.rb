# frozen_string_literal: true

module Karafka
  # Logs Karafka events on a defined structure.
  module StructuredLogger
    extend self

    # Logs the processing and completion of the message currently processed.
    # Account.current will be present if the consumption process is successful/when the consumption fails after setting current account. nil for any other applicable scenarios.
    # @param pass [Integer] indicates whether the consumption is successful
    #   - 0 - Fail
    #   - 1 - Pass
    def log(pass: 1)
      current_account = Account.current
      duration = (Time.now.utc - Current::Karafka.start_time).to_f if Current::Karafka.start_time.present? # To prevent errors when Current::Karafka.start_time is nil
      FsLogger.karafka("r_id=#{Current::Karafka.uuid},tp=,type=bg,a_id=#{current_account&.id},fs=#{current_account&.id}," \
                       "ts=#{DateHelper.convert_to_milliseconds(Time.now.utc.to_f)},p=freshservice,svc=itildesk,type=bg," \
                       "d=#{DateHelper.convert_to_milliseconds(duration)},pass=#{pass},ptype=#{Current::Karafka.payload_type}," \
                       "part=#{Current::Karafka.partition},off=#{Current::Karafka.offset},jid=#{Current::Karafka.job_id},tp=#{Current::Karafka.traceparent}")
    end
  end
end
