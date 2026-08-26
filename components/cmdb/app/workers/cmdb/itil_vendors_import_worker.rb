# frozen_string_literal: true

class Cmdb::ItilVendorsImportWorker < Struct.new(:params)
  include Itil::RedisKeys
  include Itil::OthersRedis
  include Asset::ConfigItemValidation
  include ImportUtil
  include Redis::IntegrationsRedis

  def perform
    @account = Account.current
    @import_user = @account.all_users.find(params[:user_id])
    @import_user.make_current
    @import_object = fetch_import_object_vendors(@account, params, @import_user)
    import(params[:vendors]["fields"], params[:file_path])
  end

  def fetch_import_object_vendors(account, params, user = nil)
    Cmdb::VendorsImport.new(account, params, user)
  end

  def load_default_fields(row, fields)
    @account.vendor_form.default_fields.each do |default_field|
      if Cmdb::VendorsImport::ADDRESS_FIELDS.include?(default_field.name)
        @data_hash["address_attributes"][default_field.name] = row[fields[default_field.position.to_s].to_i] unless fields[default_field.position.to_s].empty?
      else
        @data_hash[default_field.name] = row[fields[default_field.position.to_s].to_i] unless fields[default_field.position.to_s].empty?
      end
    end
  end

  def load_custom_fields(row, fields)
    @account.vendor_form.custom_fields.each do |custom_field|
      field_mapping = fields[custom_field.position.to_s]
      next if field_mapping.blank?
      csv_value = row[field_mapping.to_i]
      next if csv_value.blank?
      @data_hash['custom_field'][custom_field.name] = process_custom_field_value(custom_field, csv_value)
    end
  end

  def process_custom_field_value(custom_field, value)
    return value unless custom_field.field_type == :custom_dropdown

    value_str = value.to_s.strip
    return nil if value_str.blank?

    choice = custom_field.choices.find { |c| c.value.to_s.strip == value_str }
    choice ? choice.id : nil
  end

  def load_attributes(row, fields)
    @data_hash = {}
    @data_hash["address_attributes"], @data_hash["custom_field"] = {}, {}
    load_default_fields(row, fields)
    load_custom_fields(row, fields)
    @data_hash["address_attributes"]["address1"] = @data_hash["address_attributes"].delete("address")
    @data_hash["contact_name"] = @data_hash.delete("primary_contact") # Default Field's name is primary_contact, but in Model we need contact_name

    raise 'name_is_blank' if @data_hash["name"].blank?
    raise 'name_less_than_2' if @data_hash["name"].strip.length < 2
  end

  private

  def import(fields, file_path)
    @redis_key = Redis::RedisKeys.key(:vendors_import, @account.id)
    failure_redis_key = Redis::RedisKeys.key(:vendors_import_failure, @account.id)
    failed_count = 0
    failure_hash = {}
    read_file file_path
    @rows.shift
    @rows.each.with_index(2) do |row, row_index|
      begin
        load_attributes(row, fields)
        @vendor = @account.itil_vendors.find_by(name: @data_hash["name"])
        if @vendor.nil?
          @vendor = @account.itil_vendors.build(@data_hash)
          @vendor.save!
          increment_redis_key(@redis_key, :added)
        else
          @vendor.attributes = @data_hash
          @vendor.save!
          increment_redis_key(@redis_key, :updated)
        end
      rescue => err
        increment_redis_key(@redis_key, :failed)
        err_msg = ERROR_MSG[err.message]
        err_msg = if err_msg.present?
                    (err_msg.size == 2) ? [I18n.t(err_msg[0]), I18n.t(err_msg[1])] : ["-", I18n.t(err_msg[0])]
                  else
                    ["-", @vendor.errors.full_messages.join(", ")]
                  end
        if failed_count < MAX_FAILED_DISPLAY_COUNT
          set_others_redis_rpush(failure_redis_key, "#{err_msg[0]}~#{row_index}~#{err_msg[1]}", 3600)
          failure_hash[row_index] = err_msg
        end
        failed_count += 1
        Rails.logger.debug "ERROR: #{err}"
      end
    end
  ensure
    set_others_hash_key(@redis_key, :import_in_progress, false)
    @account.vendors_import&.destroy
    User.reset_current_user
    Admin::DataImportMailer.vendors_import_status_email(user: @import_user, error_hash: failure_hash,
                                                        import_status: get_others_hash_keys(@redis_key), from: @account.default_friendly_email).deliver_custom
  end

  def increment_redis_key(redis_hash, hash_key)
    increment_others_hash_key(redis_hash, hash_key)
  end
end
