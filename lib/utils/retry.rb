# frozen_string_literal: true

module Utils
  module Retry
    BACKOFF_NO_JITTER = -> (**options) do
      max_wait = options[:max_wait] || 4.0
      -> (context) { [max_wait, (2.0)**(context[:try] - 1)].min.round(2) }
    end

    BACKOFF_DECORRELATED_JITTER = -> (**options) do
      base_wait = options[:base_wait] || 1.0
      max_wait = options[:max_wait] || 4.0
      -> (context) do
        prev_wait = [base_wait, context[:wait]].max
        [max_wait, rand(base_wait..prev_wait * 3)].min.round(2)
      end
    end

    RETRY_ON_EXCEPTION = -> (**_options) do
      -> (context) do
        e = context[:exception]
        e || (return false)
        info = {class: e.class, message: e.message, count: context[:try], wait: context[:wait]}
        TaggedLogger.info(info, 'RetryOnException')
        true
      end
    end

    RETRY_ON_EXCEPTION_LIST = -> (**options) do
      -> (context) do
        Array(options[:exceptions]).include?(context[:exception].class) || (return false)
        info = {count: context[:try], wait: context[:wait]}
        TaggedLogger.info(info, 'RetryOnException')
        true
      end
    end

    def self.try_with_backoff!(**options)
      ctx = {
        try:                1,
        wait:               0.0,
        total_wait:         0.0,
        result:             nil,
        exception:          nil,
        raise_exception:    options.fetch(:raise_exception, true),
        max_tries:          options[:max_tries] || 4,
        calc_next_wait:     options[:calc_next_wait] || BACKOFF_NO_JITTER.call(),
        retry_condition:    options[:retry_condition] || RETRY_ON_EXCEPTION.call(),
      }

      while ctx[:try] <= ctx[:max_tries]
        ctx[:result] = nil
        ctx[:exception] = nil

        begin
          ctx[:result] = yield(ctx)
        rescue => e
          ctx[:exception] = e
        end

        should_retry = ctx[:retry_condition].call(ctx)
        ((ctx[:try] >= ctx[:max_tries]) || !should_retry) && break

        ctx[:wait] = ctx[:calc_next_wait].call(ctx)
        ctx[:total_wait] += ctx[:wait]
        sleep(ctx[:wait])

        ctx[:try] += 1
      end

      ctx[:exception] && ctx[:raise_exception] && (raise ctx[:exception])
      ctx
    end
  end
end
