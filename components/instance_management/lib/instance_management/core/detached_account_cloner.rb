# frozen_string_literal: true

module InstanceManagement
  module Core
    class DetachedAccountCloner
      def clone(clone_params)
        Sharding.select_shard_of(clone_params[:account_id]) do
          Rails.logger.info "Account_id: #{clone_params[:account_id]}"
          source_account = Account.fetch_by_id(clone_params[:account_id]).make_current

          source_account.enable_im_detached_clone! unless source_account.im_detached_clone?
          unless source_account.im_detached_clone?
            Rails.logger.error("Clone process aborted: im_detached_clone not enabled for #{source_account.id}")
            return
          end
          target_domain = (clone_params[:target_domain].presence || 'fs-test')
          enqueue_detach_clone_job(source_account, clone_params[:agent_email], target_domain, clone_params[:different_dest_pod], clone_params[:request_params])
        end
      end

      private

      def enqueue_detach_clone_job(source_account, agent_email, target_domain, different_dest_pod, request_params)
        user = Account.current.users.find_by(email: agent_email).make_current
        InstanceManagement::ClonedInstance.create_default_instance

        if Account.current.cloned_instance.blank?
          Rails.logger.info("Clone job aborted: Failed to create default instance: #{source_account.id}")
          return
        end

        add_data = { detached_clone: true }
        add_data[:cross_pod] = true if different_dest_pod

        im_clone_ins = InstanceManagement::ClonedInstance.new(
          name: target_domain,
          description: "Custom clone for #{Account.current.name}",
          clone_type: InstanceManagement::ClonedInstance.clone_types[:test_instance],
          status: InstanceManagement::ClonedInstance.statuses[:in_progress],
          created_by: user.api_name,
          updated_by: user.api_name,
          source_account_id: source_account.id,
          parent_account_id: source_account.id,
          additional_data: add_data
        )
        ins_status = im_clone_ins.save!

        if different_dest_pod
          $redis_others.set(Itil::RedisKeys::IM_CROSS_POD_SIGN_UP_PARAMS % { account_id: Account.current.id, cloned_instance_id: im_clone_ins.id }, request_params.to_json)
          $redis_others.expire(Itil::RedisKeys::IM_CROSS_POD_SIGN_UP_PARAMS % { account_id: Account.current.id, cloned_instance_id: im_clone_ins.id }, 24.hours.second.to_i)
        end
        Rails.logger.info("Success! Custom cloned instance created for #{source_account.id}") if ins_status.is_a?(TrueClass)
      end
    end
  end
end
