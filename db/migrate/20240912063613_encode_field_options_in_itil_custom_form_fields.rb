class EncodeFieldOptionsInItilCustomFormFields < ActiveRecord::Migration[6.1]
  shard :none
  def self.up
    sql = 'ALTER TABLE itil_custom_form_fields
           MODIFY field_options TEXT CHARACTER SET utf8mb4 COLLATE utf8mb4_bin'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end

  def self.down
    sql = 'ALTER TABLE itil_custom_form_fields
           MODIFY field_options TEXT CHARACTER SET utf8 COLLATE utf8_unicode_ci'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end
end
