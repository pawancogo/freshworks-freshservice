class AddManageStatusPageSplitPrivToRoles < ActiveRecord::Migration[6.1]
  shard :none

  POD_NAME = 'LOCAL'.freeze
  SCRIPT_BATCH_NUM = 1
  STOP_MIGRATION_KEY = 'SP_ROLE_SPLIT_MIGRATION_STOP_MIGRATION_KEY:%{POD_NAME}_%{SCRIPT_BATCH_NUM}'.freeze
  LAST_PROCESSED_ACCOUNT = 'SP_ROLE_SPLIT_MIGRATION_LAST_PROCESSED_ACCOUNT:%{POD_NAME}_%{shard_name}'.freeze
  FAILED_ACCOUNTS_KEY = 'SP_ROLE_SPLIT_MIGRATION_FAILED_ACCOUNTS'.freeze
  SLEEP_TIME = 10
  ROLES_SLEEP_COUNT = 1000

  NEW_CHANGE_SP_MAINTENANCE_PRIVILEGES = %i[upsert_change_status_page_maintenances delete_change_status_page_maintenances].freeze
  NEW_SP_MAINTENANCE_PRIVILEGES = %i[upsert_status_page_maintenances delete_status_page_maintenances].freeze
  ROLES_TO_BE_UPDATED = ['Account Admin', 'IT Supervisor', 'Change Manager', 'IT Ops Agent', 'Workspace Admin'].freeze

  @roles_updated_count = 1

  class << self
    def add
      Current::MigrationQueue.enable_migration_queue!
      initialize_csv_tracking

      Sharding.run_on_all_shards do |shard_name|
        next unless shard_name == 'shard_1'
        puts "[SP_ROLE_SPLIT_MIGRATION]-#{shard_name} privilege addition started for - #{POD_NAME}_#{shard_name}"
        process_shard(shard_name, :add)
      end
      send_migration_failed_email
    end

    def remove
      Current::MigrationQueue.enable_migration_queue!
      initialize_csv_tracking

      Sharding.run_on_all_shards do |shard_name|
        next unless shard_name == 'shard_1'
        puts "[SP_ROLE_SPLIT_MIGRATION]-#{shard_name} privilege removal started for shard - #{POD_NAME}_#{shard_name}"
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
      migration_account_counter = 0

      AccountIterator.each(joins: [:subscription], conditions: ['accounts.id > ?', migration_account_counter]) do |account|
        puts "[SP_ROLE_SPLIT_MIGRATION]-#{shard_name} #{action} - pod: #{POD_NAME}, account: #{account.id}"
        begin
          process_account_roles(account, shard_name, action)
        rescue => e
          handle_account_error(account, shard_name, e)
        end

      end
    end

    def process_account_roles(account, shard_name, action)
      account.system_user_from_cache.make_current if account.system_user_from_cache.present?
      process_default_roles(account, shard_name, action)
      process_custom_roles(account, shard_name, action)
    end

    def process_default_roles(account, shard_name, action)
      account.roles.where(default: true, name: ROLES_TO_BE_UPDATED).each do |role|
        begin
          

          next unless should_update_role?(role)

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
          

          next unless should_update_role?(role)

          invoke_sleep_if_needed(shard_name, account.id)

          update_privileges(role, action)
        rescue => e
          handle_account_error(account, shard_name, e)
        end
      end
    end

    def should_update_role?(role)
      abilities = role.abilities
      abilities.include?(:manage_change_status_page_maintenances) || abilities.include?(:manage_status_page_maintenances)
    end

    def get_extra_privileges(role)
      abilities = role.abilities
      new_privileges = []
      new_privileges = new_privileges.concat(NEW_CHANGE_SP_MAINTENANCE_PRIVILEGES) if abilities.include?(:manage_change_status_page_maintenances)
      new_privileges = new_privileges.concat(NEW_SP_MAINTENANCE_PRIVILEGES) if abilities.include?(:manage_status_page_maintenances)
      new_privileges
    end

    def update_privileges(role, action)
      abilities = role.abilities
      extra_privileges = get_extra_privileges(role)
      puts "[SP_ROLE_SPLIT_MIGRATION] - pod: #{POD_NAME}, role: #{role.name}, action: #{action}, extra privileges: #{extra_privileges}"
      return if extra_privileges.empty?

      @roles_updated_count += 1
      updated_abilities = action == :add ? (abilities + extra_privileges) : (abilities - extra_privileges)
      puts "[SP_ROLE_SPLIT_MIGRATION] - pod: #{POD_NAME}, role: #{role.name}, action: #{action}, updated_abilities: #{updated_abilities.join(', ')}"
      puts "[SP_ROLE_SPLIT_MIGRATION] - pod: #{POD_NAME}, role: #{role.name}, action: #{action}, before privileges: #{role.privileges}"
      role.privileges = Role.privileges_mask(updated_abilities)
      puts "[SP_ROLE_SPLIT_MIGRATION] - pod: #{POD_NAME}, role: #{role.name}, action: #{action}, after privileges: #{Role.privileges_mask(updated_abilities)}"
      role.save!
    end

    def invoke_sleep_if_needed(shard_name, account_id)
      if @roles_updated_count % ROLES_SLEEP_COUNT == 0
        puts "[SP_ROLE_SPLIT_MIGRATION]-#{shard_name} Sleep for privileges Migration - pod: #{POD_NAME}, shard: #{shard_name}, account: #{account_id}, roles_updated_count: #{@roles_updated_count}"
        sleep SLEEP_TIME
      end
    end

    def handle_account_error(account, shard_name, error)
      @failed_accounts << [shard_name, account.id, error.message]
      puts "[SP_ROLE_SPLIT_MIGRATION]-#{shard_name} Exception occurred for pod - #{POD_NAME}, shard - #{shard_name}, account: #{account.id} : #{error.message}"
      puts error.backtrace.join("\n")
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
