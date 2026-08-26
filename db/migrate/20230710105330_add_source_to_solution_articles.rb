class AddSourceToSolutionArticles < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    sql = 'ALTER TABLE solution_articles ADD COLUMN source tinyint UNSIGNED NOT NULL DEFAULT 1'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end

  def self.down
    sql = 'ALTER TABLE solution_articles DROP COLUMN source'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end
end
