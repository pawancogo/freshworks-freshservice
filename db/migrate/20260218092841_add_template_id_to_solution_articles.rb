# frozen_string_literal: true
class AddTemplateIdToSolutionArticles < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE solution_articles ADD COLUMN template_id bigint(20) DEFAULT NULL, ADD INDEX index_solution_articles_on_account_id_and_template_id (account_id, template_id);'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = 'ALTER TABLE solution_articles DROP INDEX index_solution_articles_on_account_id_and_template_id, DROP COLUMN template_id;'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
