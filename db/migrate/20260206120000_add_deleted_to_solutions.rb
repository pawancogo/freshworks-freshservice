# frozen_string_literal: true

class AddDeletedToSolutions < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    sql_articles = <<-SQL
      ALTER TABLE solution_articles
        ADD COLUMN deleted TINYINT(1) NOT NULL DEFAULT 0,
        ADD INDEX index_solution_articles_on_account_id_and_deleted (account_id, deleted)
    SQL
    MigrationTemplates.execute!('alter_table', sql: sql_articles)

    sql_folders = <<-SQL
      ALTER TABLE solution_folders
        ADD COLUMN deleted TINYINT(1) NOT NULL DEFAULT 0,
        ADD INDEX index_solution_folders_on_account_id_and_deleted (account_id, deleted)
    SQL
    MigrationTemplates.execute!('alter_table', sql: sql_folders)

    sql_categories = <<-SQL
      ALTER TABLE solution_categories
        ADD COLUMN deleted TINYINT(1) NOT NULL DEFAULT 0,
        ADD INDEX index_solution_categories_on_account_id_and_deleted (account_id, deleted)
    SQL
    MigrationTemplates.execute!('alter_table', sql: sql_categories)
  end

  def self.down
    sql_articles = <<-SQL
      ALTER TABLE solution_articles
        DROP INDEX index_solution_articles_on_account_id_and_deleted,
        DROP COLUMN deleted
    SQL
    MigrationTemplates.execute!('alter_table', sql: sql_articles)

    sql_folders = <<-SQL
      ALTER TABLE solution_folders
        DROP INDEX index_solution_folders_on_account_id_and_deleted,
        DROP COLUMN deleted
    SQL
    MigrationTemplates.execute!('alter_table', sql: sql_folders)

    sql_categories = <<-SQL
      ALTER TABLE solution_categories
        DROP INDEX index_solution_categories_on_account_id_and_deleted,
        DROP COLUMN deleted
    SQL
    MigrationTemplates.execute!('alter_table', sql: sql_categories)
  end
end
