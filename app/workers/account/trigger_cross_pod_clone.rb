# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class Account::TriggerCrossPodClone < BaseWorker
  include InstanceManagement::Core::Helpers::StorageHelper

  sidekiq_options queue: :account_clone

  def perform(args)
    begin
      Sharding.select_latest_shard do
        args.deep_symbolize_keys!
        create_account(args)
        import_data(args)
      end
    rescue => e
      Rails.logger.error("Account clone failed with error #{e.message}, Trace is -\n#{e.backtrace.join("\n")}")
      set_shard_status_not_found
      # Sending email using deliver custom here, since send_with_sidekiq needs Account.current to set
      SandboxNotifier.send_mail({ subject: 'Account clone failed in destination pod', link: args[:source_domain],
                                                        to_email: args[:notify_to], from_email: AppConfig[:from_email], type: Sandbox::Helper::EmailHelper::CLONE_FAILURE}).deliver_custom
    ensure
      Account.reset_current
      User.reset_current
      Workspace.reset_current
    end
  end

  private

  def create_account(args)
    InstanceManagement::ClonedInstance.upsert({
      name: "#{args[:prod_name]}(#{args[:clone_instance_name]}) #{I18n.t('instance_management.cloned_instance.production')}",
      description: "Custom cross pod clone for #{args[:prod_name]}",
      status: InstanceManagement::ClonedInstance.statuses[:in_progress],
      clone_type: InstanceManagement::ClonedInstance.clone_types[:test_instance],
      source_account_id: args[:source_account_id],
      parent_account_id: args[:source_account_id],
      cloned_account_id: args[:source_account_id],
      additional_data: { 'source_region': args[:source_region], 'cross_pod': true, 'detached_clone': true }
    })
    cloned_instance = InstanceManagement::ClonedInstance.find_by(cloned_account_id: args[:source_account_id])

    args[:cloned_instance_id] = cloned_instance.id
    @new_account = InstanceManagement::InstanceCreator.new.create_clone_account(nil, nil, cloned_instance, args)
    return if args[:source_account_meta].blank?

    Rails.logger.info "Storing source account meta for cross pod clone account_id: #{@new_account.id}, source_account_meta: #{args[:source_account_meta]}"
    cross_pod_meta_key = Itil::RedisKeys::IM_CROSS_POD_EXTRA_META % { account_id: @new_account.id }
    $redis_others.set(cross_pod_meta_key, args[:source_account_meta].to_json)
    $redis_others.expire(cross_pod_meta_key, 7.days.to_i)
  end

  def import_data(args)
    config_set = InstanceManagement::ConfigSet.new(
      account_id: args[:source_account_id],
      id: args[:export_config_set_id],
      source_account_id: Account.current.id,
      name: "Account Clone Cross Pod Config Set - #{args[:source_account_id]} - #{Account.current.id}"
    )
    move_files_to_local_pod(config_set)

    InstanceManagement::DataImportWorker.new.perform({
      account_id:             Account.current.id,
      source_account_id:      Account.current.id,
      target_account_id:      Account.current.id,
      cloned_instance_id:     args[:cloned_instance_id],
      current_user_email:     args[:notify_to],
      export_config_set_id:   config_set.id,
      config_set_path:        config_set.export_path,
      config_set_name:        config_set.name,
      workspace_api_name:     'global',
      final_pass:             true
    })
  end
end
