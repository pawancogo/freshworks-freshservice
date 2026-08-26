module DataMigrationHelper

  def create_data_migration_mappings(options)
    source_workspace_id = options[:source_workspace_id]
    target_workspace_id = options[:target_workspace_id]
    group_mappings = options.fetch(:group_mappings, [])
    @account.data_migration_mappings.create({
                                                source_workspace_id: source_workspace_id,
                                                target_workspace_id: target_workspace_id,
                                                group_mappings: group_mappings
                                            })
  end

  def create_data_migration(options)
    params = {
        account_id: @account.id,
        migration_type: options[:migration_type] || 'ticket',
        created_by: options[:user] || User.current,
        status: options[:status] || 0,
        total_count: options[:total_count] || 0,
        triggered_at: options[:triggered_at] || Time.zone.now,
        source_workspace_id: options[:source_workspace_id],
        target_workspace_id: options[:target_workspace_id],
        config: {'filter_hash': options[:filter_hash] || []}
    }
    data_migration = DataMigration.new(params)
    data_migration.save!
    data_migration
  end
end