class AddUniqueIndexForOutgoingEmailFailure < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_query = 'ALTER TABLE outgoing_email_failures ADD UNIQUE INDEX index_outgoing_email_failures_on_acc_failable_type_email_reason (account_id, failable_id, failable_type, email_type, email, failure_reason);'
    MigrationTemplates.execute!('alter_table', sql: alter_query)
  end

  def self.down
    alter_query = 'ALTER TABLE outgoing_email_failures DROP INDEX index_outgoing_email_failures_on_acc_failable_type_email_reason;'
    MigrationTemplates.execute!('alter_table', sql: alter_query)
  end
end
