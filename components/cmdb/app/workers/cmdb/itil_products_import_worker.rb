# frozen_string_literal: true

class Cmdb::ItilProductsImportWorker < Struct.new(:params)
  include Itil::RedisKeys
  include Itil::OthersRedis
  include Asset::ConfigItemValidation
  include ImportUtil
  include Redis::IntegrationsRedis

  def load_attributes(row, fields)
    @data_hash = {}
    Cmdb::ProductsImport::DEFAULT_FIELDS.each do |key, value|
      @data_hash[key] = row[fields[value].to_i] unless fields[value].blank?
    end
    raise 'name_is_blank' if @data_hash[:name].blank?
    raise 'invalid_ci_type' unless (@data_hash[:ci_type] = ci_product_types.detect { |item| item.label == @data_hash[:ci_type] })
    @data_hash
  end

  def fetch_import_object_products(account, params, user = nil)
    Cmdb::ProductsImport.new(account, params, user)
  end

  def ci_product_types
    @ci_product_types ||= @account.ci_types.product_ci_types
  end

  def perform
    @account = Account.current
    @import_user = @account.all_users.find(params[:user_id])
    @import_user.make_current
    @import_object = fetch_import_object_products(@account, params, @import_user)
    import(params[:products]['fields'], params[:file_path])
  end

  def import(fields, file_path)
    @redis_key = Redis::RedisKeys.key(:products_import, @account.id)
    failure_redis_key = Redis::RedisKeys.key(:products_import_failure, @account.id)
    failed_count = 0
    failure_hash = {}
    read_file file_path
    @rows.shift
    @rows.each.with_index(2) do |row, row_index|
      begin
        load_attributes(row, fields)
        save_item
      rescue => err
        increment_redis_key(@redis_key, :failed)
        err_msg = ERROR_MSG[err.message]
        err_msg = if err_msg.present?
                    (err_msg.size == 2) ? [I18n.t(err_msg[0]), I18n.t(err_msg[1])] : ['-', I18n.t(err_msg[0])]
                  else
                    ['-', @product.errors.full_messages.join(', ')]
                  end
        if failed_count < MAX_FAILED_DISPLAY_COUNT
          # To handle the error message I18n translation
          set_others_redis_rpush(failure_redis_key, "#{err_msg[0]}~#{row_index}~#{err_msg[1]}", 3600)
          failure_hash[row_index] = err_msg
        end
        failed_count += 1
        Rails.logger.debug "ERROR: #{err}"
      end
    end
    ensure
      set_others_hash_key(@redis_key, :import_in_progress, false)
      @account.products_import&.destroy
      User.reset_current_user
      Admin::DataImportMailer.products_import_status_email(user: @import_user, error_hash: failure_hash,
                                                           import_status: get_others_hash_keys(@redis_key), from: @account.default_friendly_email).deliver_custom
  end

  def save_item
    begin
      @product = @account.itil_products.find_by(name: @data_hash[:name])
      depreciation = @account.cmdb_depreciations.find_by(name: @data_hash[:depreciation_type])&.id
      status = find_status(@data_hash[:status])
      mode_of_procurement = Itil::Product::MODE_OPTIONS.find { |m| m[0] == @data_hash[:mode_of_procurement] or m[1] == @data_hash[:mode_of_procurement] }
      if @product.nil?
        @product = @account.itil_products.build(name: @data_hash[:name], manufacturer: @data_hash[:manufacturer], status: status)
        @product.ci_type_id = @data_hash[:ci_type].try(:id)
        @product.acq_mode = mode_of_procurement ? mode_of_procurement[1] : Itil::Product::MODE_OPTIONS.last[1]
        @product.depreciation_id = depreciation
        @product.description = @data_hash[:description]
        @product.description_html = "<div>#{@data_hash[:description]}</div>"
        @product.save!
        increment_redis_key(@redis_key, :added)
      else
        @product.update(ci_type_id: @data_hash[:ci_type].try(:id))
        @product.update(
          manufacturer: @data_hash[:manufacturer],
          description: @data_hash[:description],
          description_html: "<div>#{@data_hash[:description]}</div>",
          depreciation_id: depreciation,
          status: status,
          acq_mode: mode_of_procurement&.last
        )
        increment_redis_key(@redis_key, :updated)
      end
    rescue Exception => e
      Rails.logger.info "Product Import exception: #{e.message} \n"
      increment_redis_key(@redis_key, :failed)
    end
  end

  def increment_redis_key(redis_hash, hash_key)
    increment_others_hash_key(redis_hash, hash_key)
  end
  def find_status(status_value)
    status = Itil::Product::STATUS_OPTIONS.find { |s| s[0] == status_value || s[1] == status_value }
    status ? status[1] : Itil::Product::STATUS_OPTIONS.first[1]
  end
end
