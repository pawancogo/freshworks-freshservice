# frozen_string_literal: true
module SearchCentralMigration
  FLAGS_LIST = Psych::load_file(Rails.root.join('config/search_central_migration.yml'))

  def global_search_central_migration?(payload_type)
    return unless payload_type
    search_central_migration_enabled?(global_search_flag(payload_type))
  end

  def analytics_search_central_migration?(payload_type)
    return unless payload_type
    search_central_migration_enabled?(analytics_search_flag(payload_type))
  end

  private

  def search_central_migration_enabled?(flag_name)
    Account.current.respond_to?(flag_name) ? Account.current.send(flag_name) : false
  end

  def global_search_flag(payload_type)
    build_flag('global_search_flag', payload_type)
  end

  def analytics_search_flag(payload_type)
    build_flag('analytics_search_flag', payload_type)
  end

  def build_flag(flag_category, payload_type)
    "mee_#{FLAGS_LIST[flag_category][payload_type]}?"
  end
end
