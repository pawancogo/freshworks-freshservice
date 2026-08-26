# frozen_string_literal: true
# rubocop:disable all
module MigrationService::Utils::TraceInRedis
  def set_trace(trace)
    BaseRedis.set_key(trace_key, trace)
  end

  def clear_trace
    BaseRedis.remove_key(trace_key)
  end

  def get_trace
    BaseRedis.get_key(trace_key)
  end

  def trace_key
    raise NotImplementedError
  end
end
# rubocop:enable all
