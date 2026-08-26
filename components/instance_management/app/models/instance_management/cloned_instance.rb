# frozen_string_literal: true
module InstanceManagement
  class ClonedInstance < ActiveRecord::Base
    not_sharded
    include ::UtilityConcerns::CentralService
    include SanitizeSetter
    include InstanceManagement::InternalInstanceConfig::Constants

    self.table_name = :cloned_instances
    self.primary_key = :id

    validates :name, uniqueness: { scope: [:parent_account_id],
                                conditions: -> { where.not(status: [:soft_deleted, :trashed]) },
                                case_sensitive: false }, presence: true
    validate :old_sandbox_status, :api_name_population_in_progress?, on: :create
    validate :validate_source_account_id, if: :validate_source_account?
    validate :validate_source_instance_status, if: :validate_source_account?
    validate :cloned_limit, on: :create

    belongs_to :cloned_account, class_name: 'Account', inverse_of: false
    belongs_to :create_user, class_name: 'User', primary_key: :api_name, foreign_key: :created_by, inverse_of: false
    belongs_to :update_user, class_name: 'User', primary_key: :api_name, foreign_key: :updated_by, inverse_of: false
    belongs_to :last_sync_user, class_name: 'User', primary_key: :api_name, foreign_key: :last_sync_by, inverse_of: false

    has_many :config_sets , class_name: 'InstanceManagement::ConfigSet', primary_key: :id, foreign_key: :source_instance_id, dependent: :destroy, inverse_of: :source_cloned_instance
    has_many :source_domain_mappings, class_name: '::DomainMapping', foreign_key: :account_id, primary_key: :source_account_id
    has_many :cloned_domain_mappings, class_name: '::DomainMapping', foreign_key: :account_id, primary_key: :cloned_account_id

    enum status: { in_progress: 0, created: 1, completed: 2, trashed: 3, creation_error: 4, sync_error: 5, destroy_error: 6, soft_deleted: 7, account_created: 8, meta_in_progress: 9, configuration_in_progress: 10, detached: 11 }

    enum clone_type: { uat: 1, test_instance: 2 }

    sanitize_setter :name, :description
    before_save :handle_post_deletion, if: -> { status_changed? && detached? }
    after_commit :handle_post_creation, on: :create
    after_commit :enqueue_instance_creation, on: :create, unless: :production?
    after_commit :destroy_cloned_account, :clean_unsynced_config_set, on: :update, if: :destroy_clone_account?
    after_commit :send_user_notification, on: :update, if: -> { status_previously_changed? && (account_created? || creation_error? || soft_deleted?) }
    after_commit :post_account_clone, on: :update, if: -> { status_previously_changed? && created? && Account.current.detached_clone_account? }
    after_commit :trigger_data_comparison, :set_esign_metering_redis, :post_cloned_instance_jobs, on: :update, if: -> { status_previously_changed? && account_created? }
    after_commit :enqueue_api_name_compare, :remove_detached_clone_flag, on: :update, if: -> { status_previously_changed? && completed? }
    after_commit :handle_post_detach_activites, on: :update, if: -> { status_previously_changed? && detached? }
    after_commit :remove_configuration_for_source_account, on: :update, if: -> { status_previously_changed? && trashed? }

    before_create :set_default_values

    scope :other_active_instances, -> { where.not(cloned_account_id: Account.current.id).where.not(status: [InstanceManagement::ClonedInstance.statuses[:trashed], InstanceManagement::ClonedInstance.statuses[:soft_deleted], InstanceManagement::ClonedInstance.statuses[:detached], InstanceManagement::ClonedInstance.statuses[:destroy_error]]) }
    scope :scheduled_for_deletion, -> { other_active_instances.select { |acc| acc.additional_data? && acc.additional_data['scheduled_for_deletion'] } }
    scope :not_scheduled_for_deletion, -> { select { |acc| acc.additional_data.nil? || !acc.additional_data['scheduled_for_deletion'] } }

    CLONED_INSTANCE_RETENTION_PERIOD = 1.month
    CLONED_LIMIT = 1

    def set_default_values
      self.source_account_id ||= Account.current.id
      self.status ||= InstanceManagement::ClonedInstance.status[:in_progress]
      self.clone_type ||= InstanceManagement::ClonedInstance.clone_types[:test_instance]
      self.created_by ||= User.current&.api_name
      self.updated_by = User.current&.api_name
    end

    def self.deleted_statuses
      [InstanceManagement::ClonedInstance.statuses[:trashed], InstanceManagement::ClonedInstance.statuses[:soft_deleted], InstanceManagement::ClonedInstance.statuses[:destroy_error], InstanceManagement::ClonedInstance.statuses[:detached]]
    end

    def self.create_default_instance
      return if Account.current.cloned_account || Account.current.detached_clone_account? || InstanceManagement::ClonedInstance.find_by(cloned_account_id: Account.current.id, parent_account_id: Account.current.id).present?
      create(
        name: "#{Account.current.name} (#{I18n.t('instance_management.cloned_instance.production')})",
        description: I18n.t('instance_management.cloned_instance.production_description'),
        clone_type: InstanceManagement::ClonedInstance.clone_types[:test_instance],
        status: Account.current.ws_configs_migration? ? InstanceManagement::ClonedInstance.statuses[:completed] : InstanceManagement::ClonedInstance.statuses[:account_created],
        created_by: Account.current.system_user_from_cache&.api_name, # TODO: Need to set signup user as the created by.
        updated_by: Account.current.system_user_from_cache&.api_name,
        source_account_id: Account.current.id,
        parent_account_id: Account.current.id,
        cloned_account_id: Account.current.id
      )
    end

    def cloned?
      !production?
    end

    def production?
      parent_account_id.eql?(cloned_account_id)
    end

    def soft_delete(options = {})
      throw(:abort) and return if production?

      handle_post_deletion
      apply_soft_delete_metadata(options)

      res = save
      MigrationService::Steps::OrganizeWs::ApiNamePopulator.try_enqueue_api_name_populator(Account.current, 'InstanceDestroy')
      res
    end

    def apply_soft_delete_metadata(options)
      self.name = "#{name} (Deleted)"
      self.status = InstanceManagement::ClonedInstance.statuses[:soft_deleted]
      self.additional_data ||= {}
      self.additional_data[:original_domain] = cloned_account_data[:full_domain]
      self.additional_data[:new_domain] = SecureRandom.hex(10)

      # Store deletion reason if provided (downgrade, feature_removed, suspension)
      self.additional_data['deleted_via'] = options[:deleted_via] if options[:deleted_via].present?
    end

    def cloned_account_data
      { id: cloned_account_id, full_domain: DomainMapping.find_by(account_id: cloned_account_id)&.domain }
    end

    def source_domain
      source_domain_mappings.main_portal.first.domain
    end

    def clone_domain
      cloned_domain_mappings.main_portal.first.domain
    end

    def self.allowed_clone_limit
      return CLONED_LIMIT if Account.current.cloned_account?
      im_limit = $redis_others.get(im_limit_key)
      im_limit.present? ? im_limit.to_i : CLONED_LIMIT
    end

    def completed_or_account_created?
      completed? || account_created?
    end

    def enqueue_soft_delete
      update_column(:additional_data, { scheduled_for_deletion: true })
    end

    def handle_post_deletion
      return if detached_clone? || InstanceManagement::ClonedInstance.allowed_clone_limit.eql?(CLONED_LIMIT)
      allowed_instance_limit, total_accounts, scheduled_for_deletion_accounts = fetch_account_data
      return if allowed_instance_limit.nil?
      scheduled_for_deletion_accounts.delete(self) if scheduled_for_deletion_accounts.include?(self)
      current_count = total_accounts.count - 1 - scheduled_for_deletion_accounts.count

      scheduled_for_deletion_accounts.first.dequeue_soft_delete if current_count < allowed_instance_limit && scheduled_for_deletion_accounts.any?
    end

    def handle_post_creation
      return if detached_clone? || InstanceManagement::ClonedInstance.allowed_clone_limit.eql?(CLONED_LIMIT)
      allowed_instance_limit, total_accounts, scheduled_for_deletion_accounts = fetch_account_data
      return if allowed_instance_limit.nil?

      current_count = total_accounts.count + 1 - scheduled_for_deletion_accounts.count

      enqueue_soft_delete if current_count > allowed_instance_limit
    end

    def dequeue_soft_delete
      return unless additional_data['scheduled_for_deletion']

      updated_additional_data = additional_data.except('scheduled_for_deletion')
      update_column(:additional_data, updated_additional_data.presence)
    end

    def populate_configuration_for_source_account(config_set_id)
      if configuration_populated?(source_account)
        if Account.current.er_sandbox_sdk?
          config_set = InstanceManagement::ConfigSet.find_by(id: config_set_id)

          MicroserviceFlowService.update_all_microservice_status({
              config_set: config_set,
              new_status: STATUS[:CONFIGURATION_SYNCED],
          })
        end
        return
      end

      # setting meta_in_progress for configuration and dependency calculation for source instance.
      if Account.current.er_sandbox_sdk?
        source_account.current_instance.configuration_in_progress! unless source_account.im_detached_clone?
      else
        source_account.current_instance.meta_in_progress!
      end
      manage_configuration_for_account(:populate, source_account_id, config_set_id)
    end

    # Returns true if the instance was deleted by system (has deleted_via set)
    def system_deleted?
      deleted_via.present?
    end

    def mark_deleted_via!(reason)
      self.additional_data ||= {}
      self.additional_data['deleted_via'] = reason
      save!
    end

    def clear_deleted_via!
      return unless additional_data&.key?('deleted_via')
      self.additional_data.delete('deleted_via')
      save!
    end

    # Returns the reason for deletion (downgrade, feature_removed, suspension, user_action)
    def deleted_via
      additional_data&.dig('deleted_via')
    end

    def detached_clone?
      additional_data&.dig('detached_clone')
    end

    private

    def self.im_limit_key
      Redis::RedisKeys::IM_CLONE_LIMIT % { account_id: Account.current.id }
    end

    def fetch_account_data
      production_account = Account.current.cloned_instances.detect(&:production?)
      return if production_account.additional_data.nil?

      allowed_instance_limit = production_account.additional_data['allowed_instance_limit'].to_i
      total_accounts = Account.current.cloned_instances.other_active_instances.order(id: :desc)
      scheduled_for_deletion_accounts = Account.current.cloned_instances.scheduled_for_deletion.sort_by { |obj| obj.id }

      [allowed_instance_limit, total_accounts, scheduled_for_deletion_accounts]
    end

    def cloned_limit
      return if detached_clone?

      cloned_create_status = [InstanceManagement::ClonedInstance.statuses[:in_progress], InstanceManagement::ClonedInstance.statuses[:created], InstanceManagement::ClonedInstance.statuses[:account_created], InstanceManagement::ClonedInstance.statuses[:completed]]
      current_instance = Account.current.current_instance
      return if current_instance.blank?

      # Returning since hierarchy clone is not supported currently
      errors.add(:base, I18n.t('activerecord.errors.models.instance_management/cloned_instance.limit_reached')) && return if current_instance.cloned?

      # reducing the size by 1 to exclude self here
      count = InstanceManagement::ClonedInstance.where(parent_account_id: current_instance.parent_account_id, status: cloned_create_status).size - 1
      return if count < InstanceManagement::ClonedInstance.allowed_clone_limit
      errors.add(:base, I18n.t('activerecord.errors.models.instance_management/cloned_instance.limit_reached'))
    end

    def cross_pod?
      additional_data&.dig('cross_pod')
    end

    def validate_source_account?
      new_record? && cloned?
    end

    def destroy_clone_account?
      (status_changed? || status_previously_changed?) && soft_deleted?
    end

    # create org_domain doing restore
    def destroy_cloned_account
      delete_org_mapping
      change_cloned_domain
      args = { method: "enque_job".freeze, id: cloned_account_id, scheduled_time: CLONED_INSTANCE_RETENTION_PERIOD.from_now.iso8601, webhook_params: { account_id: cloned_account_id, target_instance_id: id, to_invoke: 'destroy_cloned_instance'}}
      SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
    end

    def delete_org_mapping
      Rails.logger.info("delete_org_mapping::#{Account.current.id} cloned_account_id = cloned_account_id")
      SidekiqWorker.enqueue(InstanceManagement::ClonedInstanceCleanupWorker, { account_id: cloned_account_id })
      Account.current.clear_organisation_from_cache
    end

    def change_cloned_domain
      begin
        current_account = Account.current
        Account.reset_current_account
        ServiceObjects::Account::ChangeUrl.new(cloned_account_data[:full_domain], additional_data['new_domain']).perform
      ensure
        current_account.make_current
      end
    end

    def validate_source_account_id
      return if source_account_id.blank?
      errors.add(:source_account_id, :invalid_source_account) unless Account.exists?(id: source_account_id)
    end

    def validate_source_instance_status
      source_account = Account.fetch_by_id(source_account_id) || Account.current
      errors.add(:source_account_id, :invalid_source_account) unless source_account.current_instance.completed? || source_account.current_instance.account_created?
    end

    def api_name_population_in_progress?
      klass = MigrationService::Steps::OrganizeWs::ApiNamePopulator
      errors.add(:base, 'Api name population in progress; Please try again later') if klass.instance_creation_blocked?(Account.current)
    end

    def old_sandbox_status
      errors.add(:base, I18n.t('activerecord.errors.models.instance_management/cloned_instance.old_sandbox_status')) if Account.current.has_sandbox?
    end

    def enqueue_instance_creation
      if additional_data&.dig('detached_clone')
        GlobalSidekiqWorker.enqueue(InstanceManagement::DetachedInstanceWorker, {
          account_id: source_account_id,
          current_user_email: User.current.email, # will be changed to api name
          instance_mapping_id: id,
          acts_as_tenant: true
        })
      else
        GlobalSidekiqWorker.enqueue(InstanceManagement::ClonedInstanceWorker, {
          account_id: source_account_id,
          current_user_email: User.current.email, # will be changed to api name
          instance_mapping_id: id,
          acts_as_tenant: true
        })
      end
    end

    def post_account_clone
      if Account.current.ws_configs_migration?
        Account.current.clear_ws_configs_migration!
        SidekiqWorker.enqueue(OrganizeWorkspace::Enabler, {})
      end
      MigrationService::Steps::OrganizeWs::ApiNamePopulator.try_enqueue_api_name_populator(Account.current, 'DetachCloneCreation')
      Account.current.subscription.send('push_to_ubx')
      SidekiqWorker.enqueue_at(3.minutes.from_now, Interstellar::SubscriptionEventsWorker, { event: :new_signup }) if Rails.env.production?
    end

    def send_user_notification
      # this is temp code will be reverted once feature is enabled
      detached_clone_request = additional_data&.dig('detached_clone')
      if detached_clone_request && account_created?
        InstanceManagement::DetachedCloneInstanceNotifier.send_with_sidekiq(:send_mail, { subject: 'Account clone success', link: clone_domain, to_email: User.current.email, from_email: AppConfig[:from_email], type: 'Account Clone' })

        update_columns(
          source_account_id: cloned_account_id,
          parent_account_id: cloned_account_id,
          name: "#{name} (#{I18n.t('instance_management.cloned_instance.production')})",
          description: I18n.t('instance_management.cloned_instance.production_description')
        )
        MigrationService::Steps::OrganizeWs::ApiNamePopulator.try_enqueue_api_name_populator(Account.current, 'DetachCloneCreation')
      else
        cloned_instance_name = name.gsub(' (Deleted)', '')
        subject = I18n.t("instance_management.cloned_instance.email.creation.#{status.to_s}", cloned_instance_name: cloned_instance_name, domain: source_account_data[:domain])
        InstanceManagement::CloneInstanceNotifier.send_with_sidekiq(:send_mail, { subject: subject, clone_link: clone_domain, to_email: User.current.email,  type: status, cloned_instance_name: cloned_instance_name, source_instance_name: source_account_data[:name], source_link: source_account_data[:domain], user_name: User.current.name })
      end
    end

    def trigger_data_comparison
      SidekiqWorker.enqueue(InstanceManagement::DataValidator, {
        account_id: source_account_id,
        sandbox_account_id: cloned_account_id,
        acts_as_tenant: true,
        action: :alert
      })
    end

    def enqueue_api_name_compare
      SidekiqWorker.enqueue(InstanceManagement::DataComparator, {
        account_id: source_account_id,
        sandbox_account_id: cloned_account_id,
        acts_as_tenant: true
      })
    end

    def remove_detached_clone_flag
      Account.current.clear_im_detached_clone! if Account.current&.im_detached_clone?
    end

    # From app this method will not be invoked, it will be invoked as part of the script only
    def handle_post_detach_activites
      InstanceManagement::ConfigSet
        .where(
          status: InstanceManagement::ConfigSet.statuses[:not_initiated],
          operation_context: [
            InstanceManagement::ConfigSet.operation_contexts[:selective_sync],
            InstanceManagement::ConfigSet.operation_contexts[:clone_account]
          ]
        )
        .where('source_instance_id = :id OR target_instance_id = :id', id: id)
        .find_each(&:trashed!)

      MigrationService::Steps::OrganizeWs::ApiNamePopulator.try_enqueue_api_name_populator(
        Account.current,
        'InstanceDetached'
      )
    end

    def source_account_data
      @source_account_data ||= begin
        account_data = {}
        InstanceManagement::Helper::SwitchAccount.switch_account_and_run(source_account_id) do |_original_account, switched_account|
          account_data.merge!({ id: switched_account.id, name: switched_account.name , domain: switched_account.full_domain })
        end
        account_data
      end
    end

    def post_cloned_instance_jobs
      unless Account.current.er_sandbox_sdk?
        # populate configuration and dependencies for source account.
        populate_configuration_for_source_account(nil)
      end

      # setting meta_in_progress for configuration and dependency calculation for cloned instance.
      meta_in_progress!
      return if detached_clone?

      SidekiqWorker.enqueue(InstanceManagement::DependencyCalculatorWorker, {
        account_id: cloned_account_id,
        acts_as_tenant: true,
        operation_context: InstanceManagement::ConfigSet.operation_contexts[:clone_account],
        action: :populate
      })
      GlobalSidekiqWorker.enqueue(InstanceManagement::CoRecordsCloneWorker, {
        account_id: source_account_id,
        acts_as_tenant: true,
        source_account_id: source_account_id,
        target_account_id: cloned_account_id
      })
    end

    def set_esign_metering_redis
      Metering::Helper.metering_method(:e_signature, :update_trans_count, :total_transaction, Metering::Constants::E_SIGNATURE_FREE_UNIT[:sandbox] , 0)
      Metering::Helper.metering_method(:e_signature, :update_trans_count, :e_signature_used_transaction_count, 0 , 0)
    end

    def configuration_populated?(base_account)
      base_account.current_instance.completed? || base_account.ws_configs_migration? || active_clones(base_account).present?
    end

    def remove_configuration_for_source_account
      # return if any other active instance is present for source account
      return if source_account.ws_configs_migration? || active_clones(source_account).present?
      manage_configuration_for_account(:remove, source_account_id, nil, true)
    end

    def manage_configuration_for_account(action, acc_id, config_set_id = nil, status_update = false)
      SidekiqWorker.enqueue(InstanceManagement::ManageConfigurationWorker, {
          account_id: acc_id,
          acts_as_tenant: true,
          action: action,
          status_update: status_update,
          config_set_id: config_set_id
      })
    end

    def source_account
      source_account = nil
      Sharding.select_shard_of(source_account_id) do
        source_account = Account.fetch_by_id(source_account_id)
      end
      source_account
    end

    def active_clones(account)
      account.cloned_instances.where.not(id: id).where.not(cloned_account_id: account.id).where.not(status: [InstanceManagement::ClonedInstance.statuses[:trashed], InstanceManagement::ClonedInstance.statuses[:soft_deleted], InstanceManagement::ClonedInstance.statuses[:detached]])
    end

    def clean_unsynced_config_set
      Account.current.config_sets.where(status: :not_initiated).find_each(batch_size: 100) do |config_set|
        config_set.destroy
      end
    end
  end
end
