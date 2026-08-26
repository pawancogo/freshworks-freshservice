class AddDisplayIdTriggerToOffboarding < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    ActiveRecord::Base.connection.execute(Itil::TriggerSql.sql_for_populating_offboarding_requests_display_id)
  end
end
