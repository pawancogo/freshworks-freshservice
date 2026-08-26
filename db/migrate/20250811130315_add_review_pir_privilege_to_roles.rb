class AddReviewPirPrivilegeToRoles < ActiveRecord::Migration[6.1]
  shard :none

  POD_NAME = 'LOCAL_3'.freeze
  STOP_MIGRATION_KEY = 'REVIEW_PIR_MIGRATION_STOP_MIGRATION_KEY:%{POD_NAME}'.freeze
  LAST_PROCESSED_ACCOUNT = 'REVIEW_PIR_MIGRATION_LAST_PROCESSED_ACCOUNT:%{POD_NAME}_%{shard_name}'.freeze
  FAILED_ACCOUNTS_KEY = 'REVIEW_PIR_MIGRATION_FAILED_ACCOUNTS'.freeze
  SLEEP_TIME = 15
  ROLES_SLEEP_COUNT = 1000

  ROLES_TO_BE_UPDATED = ['IT Supervisor'].freeze

  @roles_updated_count = 1

  class << self
    def add
      Current::MigrationQueue.enable_migration_queue!
      initialize_csv_tracking

      Sharding.run_on_all_shards do |shard_name|
        Rails.logger.info("[REVIEW_PIR_MIGRATION]-#{shard_name} privilege addition started for - #{POD_NAME}_#{shard_name}")
        break if should_stop_migration?

        process_shard(shard_name, :add)
      end

      send_migration_failed_email
    end

    def remove
      Current::MigrationQueue.enable_migration_queue!
      initialize_csv_tracking

      Sharding.run_on_all_shards do |shard_name|
        Rails.logger.info("[REVIEW_PIR_MIGRATION]-#{shard_name} privilege removal started for shard - #{POD_NAME}_#{shard_name}")
        break if should_stop_migration?

        process_shard(shard_name, :remove)
      end

      send_migration_failed_email
    end

    private

    def initialize_csv_tracking
      @failed_accounts = []
      @failed_accounts << %i[shard_name account_id error]
    end

    def process_shard(shard_name, action)
      Sharding.run_on_shard(shard_name) do
        migration_account_counter_key = LAST_PROCESSED_ACCOUNT % { POD_NAME: POD_NAME, shard_name: shard_name }
        migration_account_counter = BaseRedis.get_key(migration_account_counter_key).to_i || 0

        # filter_hash = migration_account_counter > 0 ? { find_in_batches: { start: migration_account_counter }, conditions: "subscriptions.state IN ('active')", joins: :subscription } : { conditions: "subscriptions.state IN ('active')", joins: :subscription }

        AccountIterator.each(joins: [:subscription], conditions: ['accounts.id > ?', migration_account_counter]) do |account|
          break if should_stop_migration?

          Rails.logger.info("[REVIEW_PIR_MIGRATION]-#{shard_name} #{action} - pod: #{POD_NAME}, account: #{account.id}")

          begin
            process_account_roles(account, shard_name, action)
          rescue => e
            handle_account_error(account, shard_name, e)
          end

          BaseRedis.set_key_and_expiry(migration_account_counter_key, account.id, 172800)
        end
      end
    end

    def process_account_roles(account, shard_name, action)
      # account.system_user_from_cache.make_current if account.system_user_from_cache.present?
      process_default_roles(account, shard_name, action)
      process_custom_roles(account, shard_name, action)
    end

    def process_default_roles(account, shard_name, action)
      account.roles.where(default: true, name: ROLES_TO_BE_UPDATED).each do |role|
        begin
          break if should_stop_migration?

          invoke_sleep_if_needed(shard_name, account.id)

          update_privileges(role, action)
        rescue => e
          handle_account_error(account, shard_name, e)
        end
      end
    end

    def process_custom_roles(account, shard_name, action)
      account.roles.where(default: false).each do |role|
        begin
          break if should_stop_migration?

          invoke_sleep_if_needed(shard_name, account.id)

          update_privileges(role, action)
        rescue => e
          handle_account_error(account, shard_name, e)
        end
      end
    end

    def should_stop_migration?
      stop_redis_key = STOP_MIGRATION_KEY % { POD_NAME: POD_NAME}
      BaseRedis.get_key(stop_redis_key).to_i.eql?(-1)
    end

    def update_privileges(role, action)
      abilities = role.abilities
      @roles_updated_count += 1
      updated_abilities = (action == :add) ? (abilities + [:review_post_incident_report]) : (abilities - [:review_post_incident_report])
      Rails.logger.info "[REVIEW_PIR_MIGRATION] - pod: #{POD_NAME}, role: #{role.name}, action: #{action}, before privileges: #{role.privileges}"
      role.privileges = Role.privileges_mask(updated_abilities)
      Rails.logger.info "[REVIEW_PIR_MIGRATION] - pod: #{POD_NAME}, role: #{role.name}, action: #{action}, after privileges: #{Role.privileges_mask(updated_abilities)}"
      role.save!
    end

    def invoke_sleep_if_needed(shard_name, account_id)
      if @roles_updated_count % ROLES_SLEEP_COUNT == 0
        Rails.logger.info "[REVIEW_PIR_MIGRATION]-#{shard_name} Sleep for privileges Migration - pod: #{POD_NAME}, shard: #{shard_name}, account: #{account_id}, roles_updated_count: #{@roles_updated_count}"
        sleep SLEEP_TIME
      end
    end

    def handle_account_error(account, shard_name, error)
      BaseRedis.sadd(FAILED_ACCOUNTS_KEY, account.id)
      @failed_accounts << [shard_name, account.id, error.message]
      Rails.logger.error "[REVIEW_PIR_MIGRATION]-#{shard_name} Exception occurred for pod - #{POD_NAME}, shard - #{shard_name}, account: #{account.id} : #{error.message}"
      Rails.logger.error error.backtrace.join("\n")
    end

    def construct_csv(csv_array)
      CSVBridge.generate { |csv| csv_array.each { |f| csv << f } }
    end

    def send_migration_failed_email
      puts "Sending email"
    end

  end

  def self.up
    add
  end

  def self.down
    remove
  end

end
