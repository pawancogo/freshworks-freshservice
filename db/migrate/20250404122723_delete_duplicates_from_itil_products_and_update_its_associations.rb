class DeleteDuplicatesFromItilProductsAndUpdateItsAssociations < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    Sharding.run_on_all_shards do
      selected_ref_ids = [Cmdb::CmdbConstants::CI_TYPES[:hardware], Cmdb::CmdbConstants::CI_TYPES[:consumable]]
      associated_tables = {
        catalog_items: { foreign_key: :product_id },
        cmdb_ci_level_0_fields: { foreign_key: :bigint_ci_01, condition: "roots_ref_id IN (#{selected_ref_ids.join(',')})" },
        cmdb_contracts: { foreign_key: :product_id },
        itil_product_vendors: { foreign_key: :product_id },
        purchase_order_items: { foreign_key: :item_id }
      }

      Itil::Product.select(:account_id, :name).group(:account_id, :name).having('COUNT(*) > 1').each do |account_id_and_name|
        duplicate_product_ids = Itil::Product.where(account_id: account_id_and_name.account_id, name: account_id_and_name.name).order(:id).pluck(:id)
        next if duplicate_product_ids.empty?

        first_product_id = duplicate_product_ids.first
        duplicate_product_ids.delete(first_product_id)

        associated_tables.each do |table, data|
          condition_clause = data[:condition] ? "AND #{data[:condition]}" : ""

          ActiveRecord::Base.connection.execute <<~SQL
            UPDATE #{table}
            SET #{data[:foreign_key]} = #{first_product_id}
            WHERE account_id = #{account_id_and_name.account_id} 
              AND #{data[:foreign_key]} IN (#{duplicate_product_ids.join(',')})
              #{condition_clause};
          SQL
        end
        Itil::Product.where(account_id: account_id_and_name.account_id, id: duplicate_product_ids).delete_all
      end
    end
  end
end
