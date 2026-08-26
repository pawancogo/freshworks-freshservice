# frozen_string_literal: true

module Middleware
  module Sidekiq
    module Client
      class PayloadToS3
        PAYLOAD_SIZE_THRESHOLD = 10000 # 10KB

        def call(worker, msg, queue, redis_pool)
          if msg['payload_id'].nil? && (msg['sz'].to_i >= PAYLOAD_SIZE_THRESHOLD || ::Current::SidekiqPayloadToS3.sidekiq_payload_to_s3_enabled?)# Avoid pushing to S3 again in case of retry
            payload_id = push_to_s3(msg)
            unless payload_id.nil?
              msg['payload_id'] = payload_id
              payload_url = "https://#{AppConfig['freshops_domain']}/utility/generate_presigned_url?region=#{PodConfig['CURRENT_REGION']}&path=#{payload_id}&bucket=#{S3_CONFIG[:sidekiq_payload]}"
              msg['payload_link'] = "<a href='#{payload_url}' target='_blank'>View Payload</a>"
              msg['args'] = [{}]
            end
          end
          yield
        end

        def push_to_s3(msg)
          begin
            payload_id = Digest::SHA256.hexdigest(msg.to_s)
            CloudAdapter::Storage.store(payload_id, msg['args'].first.to_json, S3_CONFIG[:sidekiq_payload], { content_type: 'application/json' })
            payload_id
          rescue => e
            Rails.logger.error "Error while storing sidekiq payload to s3: #{e.message}"
            nil
          end
        end
      end
    end
  end
end
