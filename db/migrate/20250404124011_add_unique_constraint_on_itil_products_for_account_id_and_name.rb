class AddUniqueConstraintOnItilProductsForAccountIdAndName < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    begin
      alter_query = 'ALTER TABLE itil_products
                    DROP INDEX index_itil_products_on_account_id_name,
                    ADD UNIQUE INDEX index_itil_products_on_account_id_and_name (account_id, name);'
      MigrationTemplates.execute!('alter_table', sql: alter_query)
    rescue => e
      puts "[AddUniqueConstraintOnItilProductsForAccountIdAndName] [Up] Exception occurred #{e.message}"
    end
  end

  def self.down
    begin
      alter_query = 'ALTER TABLE itil_products
                    ADD INDEX index_itil_products_on_account_id_name (account_id, name),
                    DROP INDEX index_itil_products_on_account_id_and_name;'
      MigrationTemplates.execute!('alter_table', sql: alter_query)
    rescue => e
      puts "[AddUniqueConstraintOnItilProductsForAccountIdAndName] [Down] Exception occurred #{e.message}"
    end
  end
end
