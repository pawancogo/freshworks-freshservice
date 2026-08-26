# frozen_string_literal: true

module Middleware
  module Shoryuken
    module Server
      class JobDetailsLogger
        LOG_FILE = 'shoryuken_bb.log'
        LOG_PATH = "#{Rails.root}/log/#{LOG_FILE}"

        def call(worker_instance, queue, sqs_msg, body)
          log_hash = {}
          msg = JSON.parse body
          msg = msg.first if msg.is_a?(Array) && msg.first.is_a?(Hash)
          Thread.current[:message_uuid] = msg['uuid']

          capture_info(log_hash, worker_instance, queue, sqs_msg, msg)

          started_at = Time.zone.now
          Rails.logger.info { "#{log_prefix} started at #{started_at}" }
          begin
            yield
            log_hash[:st] = 200
          rescue ::Shoryuken::GlobalWorker::ErrorWithNoRetry
            log_hash[:st] = 500
          rescue StandardError => e
            Rails.logger.error "#{log_prefix} Error in Shoryuken #{worker_instance.class.name} :: #{Account.current.try(:id)} :: #{e.message}\n#{e.backtrace.join("\n")}"
            log_hash[:st] = 500
            raise
          ensure
            log_hash[:response_time] = (Time.zone.now - started_at).round(2)
            Rails.logger.info { "#{log_prefix} completed in: #{log_hash[:response_time] * 1000} ms" }
            log_details(log_hash)
          end
        end

        def capture_info(log_hash, worker_instance, queue, sqs_msg, msg)
          message_attributes = sqs_msg.attributes.symbolize_keys
          message_sent_timestamp = message_attributes[:SentTimestamp].to_f / 1000
          log_hash[:class] = worker_instance.class.name
          log_hash[:jid] = msg['jid']
          log_hash[:uuid] = msg['uuid']
          log_hash[:message_id] = sqs_msg.message_id
          log_hash[:account_id] = Account.current.try(:id)
          log_hash[:enqueued_at] = Time.at(message_sent_timestamp).utc
          log_hash[:pickup_time] = (Time.now.to_f - message_sent_timestamp).round(2)
          log_hash[:retry_count] = message_attributes[:ApproximateReceiveCount]
          log_hash[:shard_name] = ActiveRecord::Base.current_shard_selection.shard.to_s
          log_hash[:payload_size] = msg['sz'] ? msg['sz'] : msg['args']&.first.to_s.bytesize
          log_hash[:worker] = msg['class']
          log_hash[:queue] = queue
        rescue StandardError => e
          Rails.logger.error "Error in JobDetailsLogger, #{e.message}, #{e.backtrace[0..5].inspect}"
        end

        def log_details(log_hash)
          init_logger
          log_info = log_format(log_hash)
          @@shoryuken_bb.info log_info.to_s
        rescue StandardError => e
          Rails.logger.error "Error while writing to #{LOG_FILE}, #{e.message}"
        end

        def log_format(msg)
          "wc=#{msg[:class]}, jid=#{msg[:jid]}, wkr=#{msg[:worker]}, uid=#{msg[:uuid]}, q=#{msg[:queue]}, a=#{msg[:account_id]},"\
            " rt=#{msg[:response_time]}, ea=#{msg[:enqueued_at]}, pt=#{msg[:pickup_time]},"\
            " mi=#{msg[:message_id]}, rco=#{msg[:retry_count]}, s=#{msg[:shard_name]}, st=#{msg[:st]}, sz=#{msg[:payload_size]}"
        end

        def init_logger
          @@shoryuken_bb ||= CustomLogger.new(LOG_PATH)
        end

        def log_prefix
          "#{Process.pid} TID-#{thread_id} #{Thread.current[:shoryuken_context]}"
        end

        def thread_id
          @@thread_ids ||= {}
          @@thread_ids[Thread.current.object_id] ||= Thread.current.object_id.to_s(36)
        end
      end
    end
  end
end
