class MigrateUserCustomDateToExactDate < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    Sharding.run_on_all_shards do
      AccountIterator.each do |account|
        begin
          account.make_current
          next if account.contact_form.custom_date_contact_fields.size == 0
          ContactFieldData.where(account_id: account.id).find_each(batch_size: 1000) do |contact_field|
            change_made = false
            ('01'..'10').each do |column_no|
              column_name = "cf_date#{column_no}"
              column_value = contact_field.read_attribute_before_type_cast(column_name.to_sym)
              next unless column_value.present?
              change_made = true
              offset_hour = column_value.hour
              time = offset_hour > 11 ? column_value.end_of_day + 1 : column_value.beginning_of_day
              contact_field.send(:write_attribute, column_name.to_sym, Time.zone.local_to_utc(time))
            end
            contact_field.save if change_made
          end
        rescue => e
          Rails.logger.info("Failed for account - #{Account.current.id}, message - #{e.message}")
        end
      end
    end
  end
end
