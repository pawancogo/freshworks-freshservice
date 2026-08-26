module Asset::CiLevelFields
	def level_field_names_hash
  	@field_names ||= field_vs_name_col
  end

  #Format -> {"product_2"=>{:table_name=>"cmdb_ci_level_0_fields", :column_name=>"bigint_ci_01"}}
  def field_vs_name_col
    get_ci_type_fields.compact.inject({}) do |hash, field|
  		hash[field.name] = { :table_name => field.table_name, :column_name => field.column_name }
  		if field.field_type.to_sym == :nested_field
  			field.nested_fields.each do |nested_field|
  				hash[nested_field.name] = { :table_name => nested_field.table_name, :column_name => nested_field.column_name}
  			end
  		end
  	hash
    end || {}
  end

  def level_field_attribute attribute, args
		return level_fields_hash[attribute.to_s] unless attribute.to_s.include?("=")
		args = args.first if !args.blank? && args.is_a?(Array)
		field = level_field_names_hash[attribute.to_s.chomp("=")]
		set_levelfield_value field[:table_name].singularize, field[:column_name], args
	end

  def level_fields_hash
  	@level_fields ||= levelfield_values
  end

  def level_fields_placeholder_hash
    @placeholder_hash ||= {}.tap do |p_hash|
      get_ci_type_fields.each do |field|
        p_hash[Cmdb::CmdbHelper.custom_parameterize(field.label)] = field.name
        field.nested_fields.each { |nest| p_hash[Cmdb::CmdbHelper.custom_parameterize(nest.label)] = nest.name } if field.field_type == 'nested_field'
      end
    end
  end

  #Format -> {"product_2"=>6, "vendor_2"=>nil}
  def levelfield_values
    lvf = [cmdb_ci_level_0_field.as_json,cmdb_ci_level_1_field.as_json,cmdb_ci_level_2_field.as_json,cmdb_ci_level_3_field.as_json,cmdb_ci_level_4_field.as_json].compact.reduce({},:merge)
    level_field_names_hash.each_with_object({}) do  |(field_name, table_col_hash),values|
      values[field_name] = lvf[table_col_hash[:table_name].singularize.gsub("cmdb_","")].try(:[], table_col_hash[:column_name]) 
    end
  end

  def get_source_account_id
    source_id = author_source_id_by_type(author_type)
    source_mapping = source_mappings.find_by(source_id: source_id)
    source_mapping.source_account_id if source_mapping.present?
  end

	def assign_level_fields
    set_health_status if services?
    assign_levelfield_values level_field_attributes if level_field_attributes
  end

	def assign_levelfield_values args_hash
    validate_fields_hash(args_hash)
    begin
      level_fields_changed = nil
      changes_hash = {}
      valid_fields = valid_fields_hash(args_hash)
    	level_field_columns_hash.each do |table_name, fields_hash|
    		table = table_name.singularize
        build_level_field(table)
    		fields_hash.each do |field_name, column_name|
    			value = valid_fields[field_name]
          if Account.current.itam_dynamic_dropdown? && valid_dynamic_dd_source? && @ci_dropdown_fields.include?(field_name) && value.present?
            ci_field = @ci_dropdown_fields[field_name]
            choice_record = ci_field.picklist_values.find_by(value: value.strip)
            if choice_record.blank?
              choice_record = save_new_choice(ci_field, value.strip)
              assign_pending_positions(ci_field)
            end
            value = choice_record.value
          end
          # This allows services type fields to be nullified. This special handling needs to be removed when all ci_type's custom fields are allowed to be nullified.
          if service_aware? && !is_from_import
            set_levelfield_value table, column_name, value if valid_fields.key?(field_name)
          else
            set_levelfield_value table, column_name, value unless value.nil?
          end
    		end
        is_update_successful = generate_and_save_changes(changes_hash, fields_hash.invert, table) if send(table).changed?
        level_fields_changed ||= is_update_successful
    	end
    rescue => e
    	NewRelic::Agent.notice_error(e)
      Rails.logger.error("Failed to save asset #{self}. Exception message: #{e.message}. Exception backtrace: #{e.backtrace.first}")
      errors.add(e.message) && (raise ActiveRecord::Rollback) if from_cloud_discovery
      errors.add(:item_id, ' is not unique') and raise ActiveRecord::Rollback if e.class.eql?(ActiveRecord::RecordNotUnique)
    ensure
      if changes_hash.present?
        # touch to update asset timestamps, cannot use save as this is already an after_save callback
        touch_without_dirty_tracking if level_fields_changed && !updated_at_changed?
        sanitize_and_set_changes_hash(changes_hash)
      end
    end
  end

  def save_new_choice(dd_field, new_choice)
    dd_field.picklist_values.create(value: new_choice)
  end

  def assign_pending_positions(dd_field)
    picklist_position_redis_key = Itil::RedisKeys::CMDB_PICKLIST_POSITION_LOCK % { account_id: Account.current.id, dd_field_id: dd_field.id }
    lock_acquired = BaseRedis.set_with_nx(picklist_position_redis_key, true, 35)
    SidekiqWorker.enqueue_in(30.seconds, Asset::PicklistPositionWorker, { account_id: Account.current.id, dd_field_name: dd_field.name }) if lock_acquired # Enqueue delayed job for position evaluation if lock_acquired
  end

  def valid_dynamic_dd_source?
    (from_cloud_discovery || RequestStore.read(:channel_api))
  end

  def touch_without_dirty_tracking
    @_skip_dirty_tracking = true
    touch
    @_skip_dirty_tracking = false
  end

  def sanitize_changes(changes_hash)
    warranty_field = "warranty_#{Cmdb::CiType.hardware.id}".to_sym
    changes_hash.delete(warranty_field) if changes_hash.key?(warranty_field) && (changes_hash[warranty_field].last == 0 && changes_hash[warranty_field].first.blank?)
    # TO-DO : Remove below check after fixing Software Agent side push due to S/W Order change
    os = cmdb_ci_level_1_field&.send(:string_ci_01) if from_discovery && changes_hash.length == 1
    return unless os.present? && os.downcase.include?("mac")
    diff = (changes_hash["last_audit_date_#{Cmdb::CiType.hardware.id}".to_sym].last - changes_hash["last_audit_date_#{Cmdb::CiType.hardware.id}".to_sym].first).to_i / 86400
    changes_hash.clear if diff < 1
  end

  def level_field_columns_hash
    @field_columns ||= level_field_columns
  end

  #Format -> {"cmdb_ci_level_0_fields"=>{"status_6"=>"string_ci_01"}}
  def level_field_columns
    @ci_dropdown_fields = {}
    get_ci_type_fields.compact.inject({}) do |hash, field|
      @ci_dropdown_fields[field.name] = field if field.col_type == 'dropdown' && field.field_options.blank?
     	hash[field.table_name] ||= {} 
      hash[field.table_name].merge!({field.name => field.column_name}) unless field.column_name.blank?
      if field.field_type.to_sym == :nested_field
        field.nested_fields.each do |nested_field|
          hash[nested_field.table_name].merge!({nested_field.name => nested_field.column_name})
        end
      end
      hash
    end  || {}
  end

	def get_levelfield_value(table_name,column_name)
	  if table_name
	    send(table_name.singularize) ? send(table_name.singularize).send(column_name) : nil
	  else
	    raise ArgumentError, "Alias Not Found"
	  end
	end

	def set_levelfield_value table_name, column_name, value
		if table_name && column_name
      value = nil if !value.boolean? && value.blank?
   	  @level_fields = nil
   	  send(table_name).send("#{column_name}=",value)
		else
   	  raise ArgumentError, "Alias: not found in mapping"
		end
	end

  def parse_date(date, time="")
    date = default_date_format(date)
    (date.present? || time.present?) ? Time.parse("#{date} #{time}").to_fs(:db) : ""
  end

  def set_health_status
    return if health_present?
    if saved_change_to_id? || saved_change_to_ci_type_id?
      self.level_field_attributes = {} if level_field_attributes.nil?
      level_field_attributes["health_#{Cmdb::CiType.services.id}"] = account.features_included?(:service_awareness) ? Asset::ServiceHealthHelper.get_health_status(self) : Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:operational]
    else
      level_field_attributes&.delete("health_#{Cmdb::CiType.services.id}")
    end
  end

  private

  def validate_fields_hash(fields_hash)
    return if ParamsHelper.hash_like?(fields_hash)
    raise ArgumentError, 'Method argument must be a hash'
  end

  def build_level_field(table)
    safe_send("build_#{table}") unless safe_send(table) && safe_send(table).persisted?
  end

  def generate_and_save_changes(changes, fields, table)
    current_changes = safe_send(table).changes
    is_saved = safe_send(table).save!
    current_changes.each { |col_name, value| changes[fields[col_name].to_sym] = value if fields[col_name].present? } if is_saved # to avoid persisting failed updates
    is_saved
  end

  def sanitize_and_set_changes_hash(changes_hash)
    sanitize_changes(changes_hash) if hardware?
    @model_changes[:type_fields] = changes_hash
  end

  def health_present?
    Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS.value?(level_field_attributes&.dig("health_#{Cmdb::CiType.services.id}")&.to_i)
  end
end
