# frozen_string_literal: true
if EnvHelper.ci?
  # SqlLogSubscriber should log sql queries without account_id in them
  class SqlLogSubscriber < ActiveRecord::LogSubscriber
    SQL_GLOBAL_TABLE_REGEX = /(?:`affiliate_discounts`|SHOW CREATE TABLE|SHOW TABLES|`account_id`|SAVEPOINT active_record|create trigger|alter table|BEGIN|COMMIT|ROLLBACK|SET NAMES|SHOW VARIABLES|CREATE TABLE|ALTER TABLE|DROP TABLE|CREATE INDEX|DROP INDEX|FROM `accounts`|UPDATE `accounts`|INSERT INTO `accounts`|`oauth_applications`|`affiliate_discount_mappings`|`domain_mappings`|`shard_mappings`|`applications`|`ar_internal_metadata`|`widgets`|`subscription_plan_addons`|`sources`|`google_domains`|`subscription_affiliates`|`subscription_addons`|`subscription_announcements`|`global_blacklisted_ips`|`subscription_plans`|`schema_migrations`|`subscription_currencies`|`subscription_payments`|`organisations`|`org_accounts`|`software_directory`|`itil_asset_plans`|@@max_allowed_packet|`admin_users`|`remote_integrations_mappings`|`sandbox_jobs`|`sandbox_mapper_data`|`discovery_configurations`|`subscription_addon_mappings`|`whitelist_users`|`cloned_instances`|`software_directory`|`pod_shard_conditions`|`instance_service_module_mappings`)/
    SQL_ACCOUNT_ID_REGEX = /(?=^(?:(?!account_id).)*$)/
    SPEC_HELPER_REGEX = %r{spec/support/|spec/spec_helper}

    def sql(event)
      return unless EnvHelper.ci?
      payload = event.payload
      return if IGNORE_PAYLOAD_NAMES.include?(payload[:name])
      sql = payload[:sql]
      return if sql_ignored?(sql)
      source = extract_query_source_location(caller)
      FsLogger.sql_query("[SQL Without account_id] query: #{sql}, source: #{source}, spec_path: #{spec_path(caller)}") if source
    end

    private

    def sql_ignored?(sql)
      sql.match?(SQL_GLOBAL_TABLE_REGEX) || !sql.match?(SQL_ACCOUNT_ID_REGEX) || triggered_by_spec_helpers?(caller)
    end

    def spec_path(caller)
      caller.detect { |callstack| callstack.include?('_spec.rb') }
    end

    def triggered_by_spec_helpers?(caller)
      caller.any? { |location| location.match?(SPEC_HELPER_REGEX) }
    end
  end

  SqlLogSubscriber.attach_to :active_record if EnvHelper.ci?
end
