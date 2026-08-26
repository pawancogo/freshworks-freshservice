# frozen_string_literal: true

class AddColumnsToItilTaskAdditionalData < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE itil_task_additional_data
    ADD COLUMN `formulas` JSON DEFAULT NULL,
    ADD COLUMN `gf_richtext01` MEDIUMTEXT CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
    ADD COLUMN `gf_richtext02` MEDIUMTEXT CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
    ADD COLUMN `gf_richtext03` MEDIUMTEXT CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
    ADD COLUMN `gf_richtext04` MEDIUMTEXT CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
    ADD COLUMN `gf_richtext05` MEDIUMTEXT CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
    ADD COLUMN `gf_richtext06` MEDIUMTEXT CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
    ADD COLUMN `gf_richtext07` MEDIUMTEXT CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
    ADD COLUMN `gf_richtext08` MEDIUMTEXT CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
    ADD COLUMN `gf_richtext09` MEDIUMTEXT CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
    ADD COLUMN `gf_richtext10` MEDIUMTEXT CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL;"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE itil_task_additional_data
    DROP COLUMN `formulas`,
    DROP COLUMN `gf_richtext01`,
    DROP COLUMN `gf_richtext02`,
    DROP COLUMN `gf_richtext03`,
    DROP COLUMN `gf_richtext04`,
    DROP COLUMN `gf_richtext05`,
    DROP COLUMN `gf_richtext06`,
    DROP COLUMN `gf_richtext07`,
    DROP COLUMN `gf_richtext08`,
    DROP COLUMN `gf_richtext09`,
    DROP COLUMN `gf_richtext10`;"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
