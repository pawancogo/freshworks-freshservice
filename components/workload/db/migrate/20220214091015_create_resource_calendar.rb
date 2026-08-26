# frozen_string_literal: true

class CreateResourceCalendar < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    create_table :resource_calendar, id: false do |t|
      t.column :account_id, 'bigint unsigned', null: false
      t.column :user_id, 'bigint unsigned', null: false
      t.date :day, null: false
      t.string :entity_type, null: false
      t.column :entity_id, 'bigint unsigned', null: false
      t.integer :effort
      t.timestamps
    end
    alter_table_sql = 'CREATE index index_resource_calendar_on_account_id_user_id_day_entity_type ON resource_calendar (`account_id`,`user_id`,`day`,`entity_type`);'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
    alter_table_sql = 'CREATE unique index index_resource_calendar_on_account_id_entity_id_entity_type_day ON resource_calendar (`account_id`,`entity_id`,`entity_type`,`day`);'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    drop_table :resource_calendar
  end
end
