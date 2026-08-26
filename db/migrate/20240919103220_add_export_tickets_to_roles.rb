class AddExportTicketsToRoles < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    AccountIterator.each(joins:[:subscription]) do |account|
      begin
        account.system_user_from_cache.make_current
        account.roles.each do |role|
          if role.abilities.include?(:manage_tickets) && !role.abilities.include?(:export_tickets)
            role.privilege_list = role.abilities + [:export_tickets]
            role.save!
          end
        end
      end
    end
  end

  def self.down
    AccountIterator.each(joins:[:subscription]) do |account|
      begin
        account.system_user_from_cache.make_current
        account.roles.each do |role|
          if role.abilities.include?(:manage_tickets) && role.abilities.include?(:export_tickets)
            role.privilege_list = role.abilities - [:export_tickets]
            role.save!
          end
        end
      end
    end
  end
end
