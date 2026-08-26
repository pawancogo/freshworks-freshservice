# frozen_string_literal: true
module UserCentralConcern
    extend ActiveSupport::Concern

    def convert_custom_field_changes_format(changes)
      return changes unless BaseRedis.key_exists?(Redis::RedisKeys::USER_CENTRAL_PAYLOAD_NEW)
      cf_changes = changes[:custom_fields]
      return changes if cf_changes.blank?
      fields = account.contact_form&.all_custom_contact_fields || []
      changes[:custom_fields] = transform_cf_changes(cf_changes, fields)
      changes
    end

    def transform_cf_changes(cf_changes, fields)
      fields.each_with_object([]) do |cf, arr|
        change = cf_changes[cf.column_name.to_sym]
        next if change.blank?
        field_hash = { name: cf.name, column: cf.column_name, label: cf.label, value: cf_changes[cf.column_name.to_sym], type: cf.field_type.to_s.sub('custom_', ''), field_visibility: cf.user_field_group&.visibility }
        arr.push(field_hash)
      end
    end
end
