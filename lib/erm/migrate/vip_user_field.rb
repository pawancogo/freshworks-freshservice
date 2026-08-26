# frozen_string_literal: true
module Erm::Migrate
  class VipUserField
    # rubocop:disable Metrics/AbcSize
    # rubocop:disable Metrics/MethodLength
    def self.execute!(args = {})
      curr_account = Account.current
      return true if curr_account.is_sandbox?
      has_sandbox = curr_account.has_sandbox?
      begin
        if curr_account.contact_fields.find_by(field_type: ContactField::DEFAULT_FIELD_PROPS.dig(:default_vip_user, :type))
          Rails.logger.info("Contact field: VIP User already present for account :#{Account.current.id}")
          return true
        end
        language_field_position = curr_account.contact_fields.find_by(field_type: ContactField::DEFAULT_FIELD_PROPS.dig(:default_language, :type))&.position
        contact_fields_data = [{name: 'vip_user', label: 'Mark as VIP', label_in_portal: 'Mark as VIP', deleted: 0, field_type: :default_vip_user, position: language_field_position + 1, required_for_agent: 0, visible_in_portal: 0, editable_in_portal: 0, editable_in_signup: 0, required_in_portal: 0}]
        vip_field = curr_account.contact_fields.new(contact_fields_data).first
        vip_field.column_name = 'default'
        vip_field.contact_form_id = curr_account.contact_form.id
        vip_field.save
        Account.current.contact_form.clear_contact_fields_cache
      rescue => e
        error_msg = "Failure in Prod account :#{curr_account.id}, message: #{e.message}"
        Rails.logger.info(error_msg)
        puts error_msg
        return false
      end
      sandbox_mig = true
      if has_sandbox
        sandbox_account_id = curr_account.sandbox_account_id
        sandbox_mig = sb_update(sandbox_account_id, vip_field)
      end
      curr_account.make_current
      sandbox_mig
    end

    def self.sb_update(sandbox_account_id, vip_field)
      begin
        Sharding.select_sandbox_shard do
          Account.fetch_by_id(sandbox_account_id).make_current
          field_data = vip_field.serializable_hash({except: Sandbox::Constants::FILTER_COLUMNS})
          field_data['field_type'] = ContactField::DEFAULT_FIELD_PROPS.dig(:default_vip_user, :type)
          column_data = field_data.keys
          value_data = field_data.values
          ContactField.import column_data, [value_data], validate:  false, on_duplicate_key_ignore: true
          Account.current.contact_form.clear_contact_fields_cache
        end
      rescue => e
        error_msg = "Failure in Sandbox account :#{Account.current.id}, message: #{e.message}"
        Rails.logger.info(error_msg)
        puts error_msg
      end
      true
    end
    # rubocop:enable Metrics/AbcSize
    # rubocop:enable Metrics/MethodLength
  end
end
