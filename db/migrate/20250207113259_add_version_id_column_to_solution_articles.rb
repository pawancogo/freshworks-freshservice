class AddVersionIdColumnToSolutionArticles < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    create_column_sql = 'ALTER TABLE solution_articles ADD COLUMN version_id bigint(20)'
    MigrationTemplates.execute!('alter_table', sql: create_column_sql)
  end

  def self.down
    drop_column_sql = 'ALTER TABLE solution_articles DROP COLUMN version_id'
    MigrationTemplates.execute!('alter_table', sql: drop_column_sql)
  end
end
