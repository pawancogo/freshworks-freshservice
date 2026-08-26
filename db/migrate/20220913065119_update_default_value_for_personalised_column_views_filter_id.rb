class UpdateDefaultValueForPersonalisedColumnViewsFilterId < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    Sharding.run_on_all_shards do |shard_name|
      AccountIterator.each(select: [:id, :name]) do |account|
        begin
          column_fields = account.personalised_columns_views.where(filter_id: nil)
          column_fields.update_all(filter_id: 0)
        rescue => e
          Rails.logger.error "*** UpdateDefaultValueForPersonalisedColumnViewsFilterId error ==> account_id: #{account.id}, error: #{e.message}"
        end
      end
      puts "successfully set default values for all the accounts in shard: #{shard_name}"
    end

    alter_table_app_sql = "ALTER TABLE personalised_columns_views ALTER filter_id SET DEFAULT 0"
    MigrationTemplates.execute!("alter_table", sql: alter_table_app_sql)
  end

end
