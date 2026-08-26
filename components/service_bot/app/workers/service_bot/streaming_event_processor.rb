# frozen_string_literal: true
module ServiceBot
  class StreamingEventProcessor
    def initialize(params:, handler_class:, sequence:, retries:)
      @params = params.with_indifferent_access
      @handler_class = handler_class.constantize
      @sequence = sequence
      @retries = retries
    end

    def process
      return if @sequence > total_sequences
      return if handler.skip_streaming?(@sequence)
      if handler.stream_error?(@sequence)
        if @retries >= ServiceBot::STREAMING_MAX_RETRIES
          Rails.logger.info "Max retries reached for streaming event sequence #{@sequence}. Giving up."
          return
        end
        Rails.logger.info "Stream error for sequence #{@sequence}, retrying... #{@retries + 1}"
        SidekiqWorker.enqueue(StreamingEventWorker, { params: @params, handler_class: @handler_class.name, sequence: 1, retries: @retries + 1 }) # Retry from sequence 1 immediately
        return
      end
      handler.emit_streaming_event(@sequence)
      SidekiqWorker.enqueue_in(ServiceBot::STREAMING_DELAY, StreamingEventWorker, { params: @params, handler_class: @handler_class.name, sequence: @sequence + 1, retries: @retries }) if @sequence < total_sequences # Schedule next sequence after a delay
    end

    private

    def handler
      @handler ||= @handler_class.new(params: @params)
    end

    # Per-handler override (e.g. GChat ships 4 pulses, Slack/MSTeams ship 5). Falls back to the global default.
    def total_sequences
      @total_sequences ||= handler.respond_to?(:total_sequences) ? handler.total_sequences : ServiceBot::TYPING_EVENTS_COUNT
    end
  end
end
