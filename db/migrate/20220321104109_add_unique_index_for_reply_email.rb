class AddUniqueIndexForReplyEmail < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    begin
      alter_query = 'ALTER TABLE email_configs
                    ADD UNIQUE INDEX index_email_configs_on_account_id_and_reply_email (account_id, reply_email);'
      MigrationTemplates.execute!('alter_table', sql: alter_query)
    rescue => e
      puts "Exception occurred #{e.message}"
    end
  end

  def self.down
    begin
      alter_query = 'ALTER TABLE email_configs DROP INDEX index_email_configs_on_account_id_and_reply_email;'
      MigrationTemplates.execute!('alter_table', sql: alter_query)
    rescue => e
      puts "Exception occurred #{e.message}"
    end
  end
end
