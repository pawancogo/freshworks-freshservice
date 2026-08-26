# frozen_string_literal: true
class Account::TriggerClone < BaseWorker
  include Account::CloneImporter
  include Sandbox::HelperMethods
  include Sandbox::TableInfo

  sidekiq_options queue: :account_clone

  # rubocop:disable  Metrics/AbcSize
  def perform(args)
    begin
      Thread.current[:cross_pod_clone] = true
      args = args.deep_symbolize_keys

      # read file from S3 and store in diff_hash
      diff_hash = CloudAdapter::Storage.read(args[:s3_path], S3_CONFIG[:common_us_bucket], {region: PodConfig['GLOBAL_REGION']}) # Read from common us bucket
      diff_hash = YAML.load(diff_hash)
      agent_email = args[:agent_email] || args[:notify_to]

      # Run clone in destination pod
      filter_flag_configs(args[:options])
      import_clone_diff(args[:signup_params], diff_hash, args[:notify_to], agent_email, args[:options], args[:parent_account_support_v2_enabled], args[:parent_freshid_v2_enabled], args[:source_region])
    rescue => e
      Rails.logger.error("Account clone failed with error #{e.message}, Trace is -\n#{e.backtrace.join("\n")}")
      set_shard_status_not_found
      # Sending email using deliver custom here, since send_with_sidekiq needs Account.current to set
      SandboxNotifier.send_mail({ subject: 'Account clone failed in destination pod', link: args[:source_domain],
                                                        to_email: args[:notify_to], from_email: Freshservice::Support.email, type: Sandbox::Helper::EmailHelper::CLONE_FAILURE}).deliver_custom
    ensure
      Thread.current[:account_clone] = nil
      Thread.current[:cross_pod_clone] = nil
      Thread.current[:synergy_signup] = nil
      Thread.current[:clone_account] = nil
      Thread.current[:cloned_account_id] = nil
    end
  end
  def filter_flag_configs(options)
    return unless options && options[:prod_flag_config_lists].is_a?(Array)

    filtered_list = options[:prod_flag_config_lists].select do |flag_config|
      Account.current.respond_to?("#{flag_config}?")
    end

    options[:prod_flag_config_lists] = filtered_list
  end
  # rubocop:enable  Metrics/AbcSize
end
