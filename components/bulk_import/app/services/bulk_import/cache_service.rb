# frozen_string_literal: true

module BulkImport
  class CacheService
    JOB_STATUS_CACHE_KEY_PREFIX = 'bulk_import:job_status'.freeze

    class << self
      def cache_job_status(job_id, account_id, status_data)
        # Only cache jobs in queued or processing states
        return unless cacheable_status?(status_data[:status])
        with_cache_key(job_id, account_id) do |job_status_cache_key|
          serialized_status = status_data.to_json
          BaseRedis.set_key_and_expiry(job_status_cache_key, serialized_status, cache_ttl)
          Rails.logger.info("[BulkImport::CacheService] CACHE_WRITE key=#{job_status_cache_key} ttl=#{cache_ttl}s status=#{status_data[:status]}")
        end
      end

      def get_job_status(job_id, account_id)
        with_cache_key(job_id, account_id) do |job_status_cache_key|
          cached_status = BaseRedis.get_key(job_status_cache_key)
          if cached_status
            Rails.logger.info("[BulkImport::CacheService] CACHE_HIT key=#{job_status_cache_key}")
          else
            Rails.logger.info("[BulkImport::CacheService] CACHE_MISS key=#{job_status_cache_key}")
          end
          return nil unless cached_status
          cached_status
        rescue => e
          Rails.logger.error("[BulkImport::CacheService] CACHE_READ_ERROR key=#{job_status_cache_key} error=#{e.class}: #{e.message}")
          raise
        end
      end

      def clear_job_status(job_id, account_id)
        with_cache_key(job_id, account_id) do |job_status_cache_key|
          BaseRedis.remove_key(job_status_cache_key)
          Rails.logger.info("[BulkImport::CacheService] CACHE_DELETE key=#{job_status_cache_key}")
        end
      end

      private

      def with_cache_key(job_id, account_id)
        cache_key = build_cache_key(job_id, account_id)
        yield(cache_key)
      end

      def build_cache_key(job_id, account_id)
        "#{JOB_STATUS_CACHE_KEY_PREFIX}:#{account_id}:#{job_id}"
      end

      def cacheable_status?(status)
        # Only cache queued (1) and processing (2) jobs
        # Don't cache completed (3) or failed (4) jobs
        # Convert string enum to numeric value if needed
        numeric_status = case status.to_s.downcase
                         when 'queued' then 1
                         when 'processing' then 2
                         when 'success' then 3
                         when 'failure' then 4
                         when 'success_with_failure' then 5
                         else status.to_i
        end
        [1, 2].include?(numeric_status)
      end

      def cache_ttl
        @cache_ttl ||= begin
          ttl = BULK_IMPORT_CONFIG.dig(:cache, :ttl).to_i
          (ttl > 0) ? ttl : 300
        end
      end
    end
  end
end
