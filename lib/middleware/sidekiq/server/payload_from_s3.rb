# frozen_string_literal: true

module Middleware
  module Sidekiq
    module Server
      class PayloadFromS3
        class ReadFromS3Error < StandardError; end

        def call(worker, msg, queue)
          msg["args"][0] = read_from_s3(msg["payload_id"]) unless msg["payload_id"].nil?
          yield
        end

        def read_from_s3(payload_id)
          begin
            JSON.parse(CloudAdapter::Storage.read(payload_id, S3_CONFIG[:sidekiq_payload]))
          rescue
            raise ReadFromS3Error.new("Error in reading sidekiq payload with payload_id: #{payload_id}")
          end
        end
      end
    end
  end
end
