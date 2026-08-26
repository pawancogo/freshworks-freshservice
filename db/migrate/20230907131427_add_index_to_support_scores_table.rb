class AddIndexToSupportScoresTable < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE support_scores ADD INDEX idx_support_scores_acc_id_score_tri_user_id_created_at_score (`account_id`, `score_trigger`, `user_id`, `created_at`, `score`);'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})
  end

  def self.down
    alter_table_sql = 'ALTER TABLE support_scores DROP INDEX idx_support_scores_acc_id_score_tri_user_id_created_at_score;'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})
  end
end
