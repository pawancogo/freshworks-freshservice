# frozen_string_literal: true

module AuditLog
  module Transformers
    class Role < AuditLog::Transformers::ModuleTransformer
      include TransformerConstants

      def initialize(entry, options = {})
        super
        @role_type_id = @entry.dig(:content, :properties, :role_type)
        @role_type_text = (@role_type_id == 1) ? "admin" : "agent"
      end

      def humanize_update(humanized_changes, changes)
        process_name_update(humanized_changes)
        process_description_update(humanized_changes)
        process_privilege_change(humanized_changes)

        humanized_changes
      end

      def humanize_create(humanized_changes)
        name = @entry.dig(:content, :properties, :name)
        humanized_changes << Array.wrap(t("creation", {
          module_name: attribute_translation(@role_type_text) + " " + attribute_translation('role'),
          name: name
        }))

        description = @entry.dig(:content, :properties, :description)
        humanized_changes << Array.wrap(t('set_attribute_as_bold', {
          attribute_name: attribute_translation('description'),
          attribute_val: description
        })) if description.present?

        process_privilege_change(humanized_changes)

        humanized_changes
      end

      def humanize_destroy(humanized_changes)
        humanized_changes << Array.wrap(t('deletion', {
          module_name: attribute_translation(@role_type_text) + " " + attribute_translation('role'),
          name: @name
        }))
      end

      def process_privilege_change(humanized_changes)
        old_privileges = @entry.dig(:content, :changes, :privileges)&.first || []
        new_privileges = @entry.dig(:content, :changes, :privileges)&.last || []

        reset_privileges = handle_privilege_restrictions(old_privileges - new_privileges)
        set_privileges = handle_privilege_restrictions(new_privileges - old_privileges)

        reset_privileges.each do |privilege|
          humanized_changes << Array.wrap(t('disabled_attribute', { attribute_name: process_privilege_translation(privilege) }))
        end

        set_privileges.each do |privilege|
          humanized_changes << Array.wrap(t('enabled_attribute', { attribute_name: process_privilege_translation(privilege) }))
        end
      end

      def handle_privilege_restrictions(privileges_list)
        privileges_list = handle_privileges_for_msp(privileges_list)
        privileges_list = handle_privileges_for_irp(privileges_list)
        privileges_list = handle_privileges_for_change_risk(privileges_list)
        privileges_list
      end

      def handle_privileges_for_msp(privileges_list)
        restricted_privileges = ::Account.current.msp_enabled? ? ['manage_workspace'] : []
        privileges_list - restricted_privileges
      end

      def handle_privileges_for_irp(privileges_list)
        account = ::Account.current

        restricted_privileges = [].tap do |privileges|
          privileges.concat(Itil::RolesConstants::IRP_PRIVILEGES[:itsm_agent_availability]) unless account.itsm_agent_availability?
          privileges.concat(Itil::RolesConstants::IRP_PRIVILEGES[:route_iq]) unless account.route_iq_enabled?
          privileges.concat(Itil::RolesConstants::IRP_PRIVILEGES[:itsm_irp_agent_skills]) unless account.itsm_irp_agent_skills?
        end

        privileges_list - restricted_privileges
      end

      def handle_privileges_for_change_risk(privileges_list)
        account = ::Account.current
        change_risk_privileges = Itil::RolesConstants::CHANGE_RISK_PRIVILEGES

        restricted_privileges = [].tap do |privileges|
          unless account.change_risk_management_enabled?
            privileges.concat(change_risk_privileges[:policies])
            privileges.concat(change_risk_privileges[:profiles])
            privileges.concat(change_risk_privileges[:threshold])
          end
          privileges.concat(change_risk_privileges[:survey]) unless account.change_risk_survey_enabled?
        end

        privileges_list - restricted_privileges
      end

      def process_privilege_translation(privilege)
        privilege_translation_key = "admin.roles.privilege.#{privilege}"
        privilege_translation = I18n.t(privilege_translation_key)
        privilege_translation = I18n.t("#{privilege_translation_key}_msp") if ::Account.current.msp_enabled? && I18n.exists?("#{privilege_translation_key}_msp")
        privilege_translation
      end

      def process_name_update(humanized_changes)
        name = @entry.dig(:content, :properties, :name)
        old_name = @entry.dig(:content, :changes, :name)&.first
        if old_name.present?
          humanized_changes << Array.wrap(t('update', {
            field: attribute_translation('name'),
            previous_val: old_name,
            new_val: name
          }))
        else
          humanized_changes << Array.wrap(t("updation", {
            module_name: attribute_translation(@role_type_text) + " " + attribute_translation('role'),
            name: name
          }))
        end
      end

      def process_description_update(humanized_changes)
        new_description = @entry.dig(:content, :changes, :description)&.last
        old_description = @entry.dig(:content, :changes, :description)&.first

        if old_description.present?
          humanized_changes << Array.wrap(t('update', {
            field: attribute_translation('description'),
            previous_val: old_description,
            new_val: new_description.presence || t('none')
          }))
        elsif new_description.present?
          humanized_changes << Array.wrap(t('set_attribute_as_bold', {
            attribute_name: attribute_translation('description'),
            attribute_val: new_description
          }))
        end
      end
    end
  end
end
