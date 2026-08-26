# frozen_string_literal: true

module ServiceBot
  class LoadingEvent
    def initialize(channel_context:)
      @channel_context = channel_context
    end

    def save_epoch
      BaseRedis.set_key_and_expiry(
        "FREDDY_TYPING_#{@channel_context['fs_request_id']}",
        Time.zone.now.utc.to_f,
        60.seconds
      )
    end

    def message_sent!
      BaseRedis.set_key_and_expiry(
        "FREDDY_MESSAGE_#{@channel_context['fs_request_id']}",
        Time.zone.now.utc.to_f,
        60.seconds
      )
    end

    def message_already_sent?
      BaseRedis.key_exists?("FREDDY_MESSAGE_#{@channel_context['fs_request_id']}")
    end

    def add_delay
      loading_event_epoch = BaseRedis.get_key("FREDDY_TYPING_#{@channel_context['fs_request_id']}")
      sleep(1) if Time.zone.now.utc.to_f - loading_event_epoch.to_f < 2.seconds
    end

    def handle_message_delay
      message_sent!
      add_delay
    end
  end
end
