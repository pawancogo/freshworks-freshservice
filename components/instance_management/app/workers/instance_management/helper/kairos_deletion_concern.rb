# frozen_string_literal: true
module InstanceManagement
  module Helper
    module KairosDeletionConcern
      extend ActiveSupport::Concern

      private

      def delete_kairos_job(account_id, sb_account_id, cloned_instance_id, partition)
        status = false
        Sharding.select_shard_of(account_id) do
          account = Account.fetch_by_id(account_id).make_current
          ActsAsTenant.current_tenant = account
          perform_kairos_dequeue(account_id, sb_account_id, cloned_instance_id, partition)
          verify_kairos_job_deletion(account_id, sb_account_id)
          status = true
          Account.reset_current
          ActsAsTenant.current_tenant = nil
        end
        status
      end

      def perform_kairos_dequeue(account_id, sb_account_id, cloned_instance_id, partition)
        kairos_args = build_kairos_dequeue_args(sb_account_id, cloned_instance_id, partition)
        Scheduler::KairosScheduler.new.perform(kairos_args)
      end

      def build_kairos_dequeue_args(sb_account_id, cloned_instance_id, partition)
        {
          method: 'deque_job',
          id: sb_account_id.to_s,
          partition: partition,
          webhook_params: {
            account_id: sb_account_id,
            target_instance_id: cloned_instance_id,
            to_invoke: 'destroy_cloned_instance'
          }
        }
      end

      def verify_kairos_job_deletion(account_id, sb_account_id)
        job_id = "FS_CLONED_INSTANCE_DESTROY_#{account_id}_#{sb_account_id}"
        req_args = build_kairos_verification_request(job_id)
        ::Utils::TaggedLogger.info("kairos_request_args: #{req_args}", sout: 1)
        response = RestClient::Request.execute(req_args)
        response_body = JSON[response.body]
        ::Utils::TaggedLogger.info("kairos_request response: #{response_body}", sout: 1)
      rescue => e
        ::Utils::TaggedLogger.info("Exception = #{e.message}")
      end

      def build_kairos_verification_request(job_id)
        {
          method: :get,
          url: "#{KairosConfig['schedule_url']}#{KairosConfig['non_recurring_group_high']}/#{job_id}",
          headers: {
            'service' => KairosConfig['token'],
            'content-type' => 'application/json',
            'cache-control' => 'no-cache'
          }
        }
      end
    end
  end
end
