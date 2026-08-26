# frozen_string_literal: true
class Current
  module SidekiqPayloadToS3
    extend self
    def enable_sidekiq_payload_to_s3!
      RequestStore[:sidekiq_payload_to_s3] = true
    end

    def sidekiq_payload_to_s3_enabled?
      !!RequestStore[:sidekiq_payload_to_s3]
    end
  end
end
