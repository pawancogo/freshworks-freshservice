class AddDeleteServiceItemFieldsToRoles < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    Sharding.run_on_all_shards do
      AccountIterator.each do |account|
        begin
          account.roles.each do |role|
            if role.abilities.include?(:edit_service_catalog) && !role.abilities.include?(:delete_service_item_fields)
              role.privilege_list = role.abilities + [:delete_service_item_fields]
              role.save!
            end
          end
        rescue => e
          Rails.logger.info "Exception occurred for account: #{account.id} : #{e.message}"
        end
      end
    end
  end

  def self.down
    Sharding.run_on_all_shards do
      AccountIterator.each do |account|
        begin
          account.roles.each do |role|
            if role.abilities.include?(:edit_service_catalog) && role.abilities.include?(:delete_service_item_fields)
              role.privilege_list = role.abilities - [:delete_service_item_fields]
              role.save!
            end
          end
        rescue => e
          Rails.logger.info "Exception occurred for account: #{account.id} : #{e.message}"
        end
      end
    end
  end
end
