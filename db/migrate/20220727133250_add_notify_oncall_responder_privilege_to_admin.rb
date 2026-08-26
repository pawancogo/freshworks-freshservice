# frozen_string_literal: true

class AddNotifyOncallResponderPrivilegeToAdmin < ActiveRecord::Migration[5.2]
  shard :all
  INTENDED_ROLES = ['Account Admin', 'Admin', 'SD Supervisor', 'SD Agent', 'IT Ops Agent']
  class <<  self
    def up
      AccountIterator.each(joins: :subscription) do |account|
        next unless account.oncall_scheduling_enabled?
        roles = account.roles
        roles.each do |role|
          if intended_default_role?(role) || intended_custom_role?(role)
            role.privilege_list = role.abilities << :notify_oncall_responders if INTENDED_ROLES.include?(role.name)
            role.save!
          end
        end
        Rails.logger.info "Migrated oncall responder group privilege for Account: #{account.id}"
      end
    end

    def down
      AccountIterator.each(joins: :subscription) do |account|
        roles = account.roles
        roles.each do |role|
          role.privilege_list = role.abilities.reject! { |ability| ability.eql?(:notify_oncall_responders) }
          role.save!
        end
        Rails.logger.info "Removed oncall responder group privilege for Account: #{account.id}"
      end
    end

    def intended_default_role?(role)
      role.default_role && INTENDED_ROLES.include?(role.name)
    end

    def intended_custom_role?(role)
      role.abilities.include?(:edit_ticket_properties)
    end
  end
end
