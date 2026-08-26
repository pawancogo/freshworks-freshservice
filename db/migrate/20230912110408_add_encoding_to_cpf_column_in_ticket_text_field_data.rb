class AddEncodingToCpfColumnInTicketTextFieldData < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    sql = 'ALTER TABLE helpdesk_ticket_text_field_data
           MODIFY cpf_01 TEXT CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
           MODIFY cpf_02 TEXT CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
           MODIFY cpf_03 TEXT CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
           MODIFY cpf_04 TEXT CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
           MODIFY cpf_05 TEXT CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
           MODIFY cpf_06 TEXT CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
           MODIFY cpf_07 TEXT CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
           MODIFY cpf_08 TEXT CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
           MODIFY cpf_09 TEXT CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
           MODIFY cpf_10 TEXT CHARACTER SET utf8mb4 COLLATE utf8mb4_bin'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end

  def self.down
    sql = 'ALTER TABLE helpdesk_ticket_text_field_data
           MODIFY cpf_01 TEXT CHARACTER SET utf8 COLLATE utf8_unicode_ci,
           MODIFY cpf_02 TEXT CHARACTER SET utf8 COLLATE utf8_unicode_ci,
           MODIFY cpf_03 TEXT CHARACTER SET utf8 COLLATE utf8_unicode_ci,
           MODIFY cpf_04 TEXT CHARACTER SET utf8 COLLATE utf8_unicode_ci,
           MODIFY cpf_05 TEXT CHARACTER SET utf8 COLLATE utf8_unicode_ci,
           MODIFY cpf_06 TEXT CHARACTER SET utf8 COLLATE utf8_unicode_ci,
           MODIFY cpf_07 TEXT CHARACTER SET utf8 COLLATE utf8_unicode_ci,
           MODIFY cpf_08 TEXT CHARACTER SET utf8 COLLATE utf8_unicode_ci,
           MODIFY cpf_09 TEXT CHARACTER SET utf8 COLLATE utf8_unicode_ci,
           MODIFY cpf_10 TEXT CHARACTER SET utf8 COLLATE utf8_unicode_ci'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end
end
