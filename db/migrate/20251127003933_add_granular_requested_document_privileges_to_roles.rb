# frozen_string_literal: true
class AddGranularRequestedDocumentPrivilegesToRoles < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    Sharding.run_on_all_shards do |_shard|
      AccountIterator.each(joins: :subscription) do |account|
        account.roles.each do |role|
          abilities = role.abilities
          new_privileges = []
          new_privileges += [:view_requested_document, :generate_requested_document] if abilities.include?(:generate_view_docs)
          new_privileges += [:delete_requested_document] if abilities.include?(:manage_tickets)
          new_privileges += [:view_requested_document_restricted, :generate_requested_document_restricted] if abilities.include?(:generate_view_restricted_docs)
          if new_privileges.present?
            role.privilege_list = abilities | new_privileges
            role.save!
            Rails.logger.info "Added requested document privileges to Role: #{role.id} (#{role.name}) in Account: #{account.id}"
          end
        end
        Rails.logger.info "Migrated requested document privileges for Account: #{account.id}"
      end
    end
  end

  def self.down
    Sharding.run_on_all_shards do |_shard|
      AccountIterator.each(joins: :subscription) do |account|
        account.roles.each do |role|
          abilities = role.abilities
          all_new_privileges = [
            :view_requested_document, :delete_requested_document, :generate_requested_document,
            :view_requested_document_restricted, :delete_requested_document_restricted, :generate_requested_document_restricted
          ]
          privileges_to_remove = abilities & all_new_privileges

          if privileges_to_remove.present?
            role.privilege_list = abilities - all_new_privileges
            role.save!
            Rails.logger.info "Removed requested document privileges from Role: #{role.id} (#{role.name}) in Account: #{account.id}"
          end
        end
        Rails.logger.info "Rolled back requested document privileges for Account: #{account.id}"
      end
    end
  end
end
