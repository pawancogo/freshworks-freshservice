class AddIndexOnTicketMappings < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    add_index :ticket_mappings, ["account_id", "successor_ticket_id"],  name: :index_ticket_mappings_on_account_id_successor_ticket_id
    add_index :ticket_mappings, ["account_id", "predecessor_ticket_id"],  name: :index_ticket_mappings_on_account_id_predecessor_ticket_id
    remove_index :ticket_mappings, name: :index_ticket_mappings_on_successor_ticket_id_account_id
    remove_index :ticket_mappings, name: :index_ticket_mappings_on_predecessor_ticket_id_account_id
  end

  def self.down
    add_index :ticket_mappings, ["successor_ticket_id", "account_id"], name: :index_ticket_mappings_on_successor_ticket_id_account_id
    add_index :ticket_mappings, ["predecessor_ticket_id", "account_id"], name: :index_ticket_mappings_on_predecessor_ticket_id_account_id
    remove_index :ticket_mappings, name: :index_ticket_mappings_on_account_id_predecessor_ticket_id
    remove_index :ticket_mappings, name: :index_ticket_mappings_on_account_id_successor_ticket_id
  end
end
