# frozen_string_literal: true
module InstanceManagement
  class RestoreSandboxWorker < BaseWorker
    include InstanceManagement::Helper::DomainOrgMappingConcern
    include InstanceManagement::Helper::KairosDeletionConcern
    include InstanceManagement::Helper::FreshidRestorationConcern
    include InstanceManagement::Helper::SandboxRestorationConcern

    sidekiq_options queue: :im_sandbox, retry: 3, dead: true, failures: :exhausted

    def perform(sb_account_id, prod_account_id)
      return unless verify_subscription_and_feature_availability(prod_account_id)

      sandbox = InstanceManagement::ClonedInstance.find_by(cloned_account_id: sb_account_id)
      return unless sandbox

      sandbox_fields = build_sandbox_restoration_fields(sandbox)
      Rails.logger.info("#{sandbox_fields[:existing_domain]} restore sandbox")

      restoration_status = execute_restoration_steps(sb_account_id, prod_account_id, sandbox_fields)
      handle_restoration_completion(sandbox, sb_account_id, sandbox_fields, restoration_status)
    end

    private

    def execute_restoration_steps(sb_account_id, prod_account_id, sandbox_fields)
      domain_status = execute_domain_change(sb_account_id, sandbox_fields)
      org_mapping_status = execute_org_mapping(prod_account_id, sandbox_fields, domain_status)
      sub_status = execute_subscription_restore(sb_account_id, org_mapping_status)
      kairos_status = execute_kairos_deletion(prod_account_id, sb_account_id, sandbox_fields, sub_status)
      freshid_status = execute_freshid_restore(sb_account_id, sandbox_fields, kairos_status)
      reset_cloned_instance(prod_account_id, sandbox_fields[:cloned_instance_id], sandbox_fields[:cloned_instance_name]) if kairos_status

      {
        domain: domain_status,
        org_mapping: org_mapping_status,
        subscription: sub_status,
        kairos: kairos_status,
        freshid: freshid_status
      }
    end

    def execute_domain_change(sb_account_id, sandbox_fields)
      status = change_domain(sb_account_id, sandbox_fields[:existing_domain],
                             sandbox_fields[:old_domain], sandbox_fields[:old_full_domain])
      Rails.logger.info("Step 1: domain change .. #{status}")
      status
    end

    def execute_org_mapping(prod_account_id, sandbox_fields, domain_status)
      return false unless domain_status

      status = create_org_mapping(prod_account_id, sandbox_fields[:existing_domain],
                                   sandbox_fields[:old_full_domain], sandbox_fields[:user_email])
      Rails.logger.info("Step 2: Org mapping change .. #{status}")
      status
    end

    def execute_subscription_restore(sb_account_id, org_mapping_status)
      return false unless org_mapping_status

      status = restore_subscription(sb_account_id)
      Rails.logger.info("Step 3: subscription change .. #{status}")
      status
    end

    def execute_kairos_deletion(prod_account_id, sb_account_id, sandbox_fields, sub_status)
      return false unless sub_status

      status = delete_kairos_job(prod_account_id, sb_account_id, sandbox_fields[:cloned_instance_id], KairosWrapper::HIGH_RPM) &&
               delete_kairos_job(prod_account_id, sb_account_id, sandbox_fields[:cloned_instance_id], KairosWrapper::LOW_RPM)
      Rails.logger.info("Step 4: Kairos schedule deletion .. #{status}")
      status
    end

    def execute_freshid_restore(sb_account_id, sandbox_fields, kairos_status)
      return false unless kairos_status

      status = restore_freshid_cname(sb_account_id, sandbox_fields[:existing_domain],
                                      sandbox_fields[:old_full_domain], sandbox_fields[:user_email])
      Rails.logger.info("Step 5: restore_freshid_cname .. #{status}")
      status
    end

    def handle_restoration_completion(sandbox, sb_account_id, sandbox_fields, restoration_status)
      all_steps_successful = restoration_status.values.all?
      if all_steps_successful
        sandbox.clear_deleted_via!
        Rails.logger.info("Step 6: Cleared deleted_via flag for sandbox id: #{sb_account_id}, id: #{sandbox_fields[:cloned_instance_id]}")
      else
        Rails.logger.warn("Sandbox restore failed at some step, skipping clear_deleted_via for sandbox id: #{sb_account_id}, id: #{sandbox_fields[:cloned_instance_id]}")
      end

      Rails.logger.info("RestoreSandboxWorker finished for sandbox #{sb_account_id}: " \
        "domain: #{restoration_status[:domain]}, org: #{restoration_status[:org_mapping]}, " \
        "sub: #{restoration_status[:subscription]}, kairos: #{restoration_status[:kairos]}, " \
        "freshid: #{restoration_status[:freshid]}")
    end

    def restore_subscription(sb_account_id)
      status = false
      Sharding.select_shard_of(sb_account_id) do
        begin
          account = Account.fetch_by_id(sb_account_id).make_current
          ActsAsTenant.current_tenant = account
          Rails.logger.info("subscription:; #{account.subscription.inspect}")
          account.subscription.update(state: Billing::Constants::TRIAL)
          status = true
        rescue => e
          Rails.logger.error("restore_subscription error: #{e.message.inspect}")
        ensure
          Account.reset_current
          ActsAsTenant.current_tenant = nil
        end
      end
      status
    end

    def restore_freshid_cname(sb_account_id, existing_domain, old_full_domain, user_email)
      status = false
      Sharding.select_shard_of(sb_account_id) do
        begin
          account = Account.fetch_by_id(sb_account_id).make_current
          ActsAsTenant.current_tenant = account
          user = account.users.find_by(email: user_email)
          user.make_current if user
          enable_freshid_org_creation(account)
          status = update_freshid_account_and_mappings(account, existing_domain, old_full_domain, user, sb_account_id)
        rescue => e
          Rails.logger.error("restore_freshid_cname error: #{e.message.inspect}")
        ensure
          Account.reset_current
          ActsAsTenant.current_tenant = nil
        end
      end
      status
    end

    def reset_cloned_instance(prod_account_id, cloned_instance_id, cloned_instance_name)
      Sharding.select_shard_of(prod_account_id) do
        begin
          Rails.logger.info('reset_cloned_instance starting.....')
          account = Account.fetch_by_id(prod_account_id).make_current
          cloned_instance = account.cloned_instances.find_by(id: cloned_instance_id)
          Rails.logger.info("previous:: #{cloned_instance.inspect}")
          cloned_instance.status = 2
          additional_data = cloned_instance.additional_data
          additional_data.delete('new_domain')
          additional_data.delete('original_domain')
          cloned_instance.additional_data = additional_data
          cloned_instance.name = cloned_instance_name
          cloned_instance.update_columns(status: 2, additional_data: additional_data, name: cloned_instance_name)
          Rails.logger.info('reset_cloned_instance done.....')
        rescue => e
          Rails.logger.error("reset_cloned_instance error: #{e.message.inspect}")
        end
      end
    end
  end
end
