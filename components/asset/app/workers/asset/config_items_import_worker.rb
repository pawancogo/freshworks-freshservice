class Asset::ConfigItemsImportWorker < Struct.new(:params)

  include Itil::RedisKeys
  include Itil::OthersRedis
  include Asset::ConfigItemValidation
  include Cmdb::CmdbConstants
  include ImportUtil
  include Redis::IntegrationsRedis
  include Helpdesk::ToggleEmailNotification

  def perform
    @account = Account.current
    @ci_type = @account.ci_types.find_from_cache({id: params[:ci_type_id]})
    @import_user = @account.all_users.find(params[:user_id])
    @import_user.make_current
    @import_object = fetch_import_object(@account, @ci_type, params, @import_user)
    import(params[:items]["fields"], params[:items]["ci_type_fields"], params[:file_path])
	end

  private

  def import(fields, ci_type_fields, file_path)
    redis_key = Redis::RedisKeys.key(:cmdb_items_import, @account.id)
    failure_redis_key = Redis::RedisKeys.key(:cmdb_items_import_failure, @account.id)
    import_restart_key = Redis::RedisKeys.key(:cmdb_items_import_restart, @account.id)
    disable_user_activation(@account)
    unless get_integ_redis_key import_restart_key # restricts import restart
      failed_count = 0
      failure_hash = {}
      hardware_import = (@ci_type.root_id == @account.ci_types.hardware.id)
      read_file file_path
      @rows.shift
      set_integ_redis_key(import_restart_key, 0)
      @rows.each.with_index(2) do |row,row_index|
        begin
          item = @import_object.load_attributes(row, fields, ci_type_fields)
          unless item.nil?
            if item.ci_type_id != @ci_type.id
              raise Asset::Error::ImportError.new(Asset::CiTypeToAssetType.is_assets_enabled? ? "asset_type_mismatch" : "ci_type_mismatch")
            end
            raise Asset::Error::ImportError.new("access_denied") unless @import_user.permissible_asset?(item, :manage_ci)
            item_args = @import_object.load_item_attributes(item)
            raise Asset::Error::ImportError.new('access_denied') unless move_privilege?(item, item_args)
            item.is_from_import = true
            if item.update!(item_args)
              increment_redis_key( redis_key, :updated ) 
              @import_object.update_serial_number_hash(item, item_args, false) if hardware_import
              @import_object.update_aws_instance_hash(item,item_args,false) if @unique_aws_field
              @import_object.update_match_by_field_map(item,item_args, false) unless @ci_type.is_aws?
            end
          else
            item_args = @import_object.load_item_attributes
            raise Asset::Error::ImportError.new('access_denied') unless move_privilege?(item, item_args)
            item = @account.config_items.build(item_args)
            item.is_from_import = true
            if item.save!
              increment_redis_key( redis_key, :added ) 
              @import_object.update_serial_number_hash(item, item_args, true) if hardware_import
              @import_object.update_aws_instance_hash(item,item_args,true) if @unique_aws_field
              @import_object.update_match_by_field_map(item,item_args, true) unless @ci_type.is_aws?
            end
          end
        rescue => err
          increment_redis_key( redis_key, :failed )
          err_msg = get_error_message(err, item)

          if failed_count < MAX_FAILED_DISPLAY_COUNT
            #To handle the error message I18n translation
            set_others_redis_rpush(failure_redis_key,"#{err_msg[0]}~#{row_index}~#{err_msg[1]}",3600)
            failure_hash[row_index] = err_msg
          end
          failed_count+= 1
          Rails.logger.error "Error occurred in ConfigItemsImportWorker, account_id=#{@account.id}, exception_message=#{err.message}, backtrace=#{err.backtrace.first(10)}"
        end
      end
    end
    
    ensure
      enable_user_activation(@account)
      set_others_hash_key(redis_key, :import_in_progress, false)
      @account.config_items_import && @account.config_items_import.destroy
      User.reset_current_user
      Admin::DataImportMailer.items_import_status_email(user: @import_user, error_hash: failure_hash,
        import_status: get_others_hash_keys(redis_key)).deliver_custom
      # cleanup_file file_path
      remove_integ_redis_key(import_restart_key) # deleting the restart key
  end

  def increment_redis_key(redis_hash, hash_key)
    increment_others_hash_key(redis_hash, hash_key)
  end

  def move_privilege?(asset, asset_params)
    # update asset, without changing workspace
    return true if asset.present? && asset_params[:workspace_id] == asset.workspace_id
    @import_user.privilege?(:manage_ci, nil, options: { workspace_id:  asset_params[:workspace_id] })
  end
end
