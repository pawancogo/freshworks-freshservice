# frozen_string_literal: true

class AddUniqueIndexToCommunicationArtifacts < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    # Clean up any existing duplicates before adding unique constraint
    # Keep the earliest created record for each communication_id + artifact_id combination
    cleanup_sql = <<~SQL
      DELETE t1 FROM communication_artifacts t1
      INNER JOIN communication_artifacts t2 
      WHERE t1.communication_id = t2.communication_id 
        AND t1.artifact_id = t2.artifact_id 
        AND t1.id > t2.id;
    SQL
    MigrationTemplates.execute!('alter_table', {sql: cleanup_sql})

    # Add unique index to prevent duplicate artifact_id within the same communication
    alter_table_sql = 'ALTER TABLE communication_artifacts ADD UNIQUE INDEX idx_comm_artifacts_unique_artifact_per_comm(communication_id, artifact_id);'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})
  end

  def self.down
    # Remove the unique index
    alter_table_sql = 'ALTER TABLE communication_artifacts DROP INDEX idx_comm_artifacts_unique_artifact_per_comm;'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})
  end
end
