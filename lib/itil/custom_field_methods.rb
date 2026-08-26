module Itil::CustomFieldMethods
  
	# for creating a new custom field
  def create_field(field_details)
    type = field_details[:type]
    ff_meta_data(field_details)
    field_details.delete(:id)
    nested_fields = field_details.delete(:levels)
    delete_msg = field_details.delete(:deleted)
    #Need to put it under model
    if field_details[:date_only] == true || field_details[:placeholder].present?
      field_details[:field_options] = {}
      field_details[:field_options][:date_only] = field_details[:date_only] if field_details[:date_only] == true
      field_details[:field_options][:placeholder] = field_details[:placeholder] if field_details[:placeholder].present?
    end
    field_details.except!(:date_only, :placeholder)
    custom_field = @custom_field_obj.build(custom_field_permit_keys(field_details))
    custom_field.name = field_name(field_details[:name], field_details[:label], @parent.id)
    custom_field.position ||= @custom_field_obj.maximum(:position).to_i + 1
    if type.eql?('dropdown') && field_details[:field_type] == 'custom_lookup'
      @invalid_fields.push(custom_field) and custom_field.errors.add(:base, I18n.t("non_supported_feature")) and return unless Account.current.itam_asset_custom_lookup?
      custom_field.name = "#{Import::CustomField::PREFIX_KEY_FIELDS[field_details[:field_type]]}#{custom_field.name}" # Use Prefix to the name for a Custom Lookup Field type
    end
    if field_details[:column_name].blank?
      custom_field.errors.add(:base, delete_msg ? I18n.t("custom_fields.shortly_available") : I18n.t("custom_fields.limit_reached") )
      @invalid_fields.push(custom_field) and return 
    end
    custom_field.col_type = type  
    @invalid_fields.push(custom_field) and return unless custom_field.save
    if custom_field.field_type == "nested_field"
      (nested_fields || []).each do |nested_field|
        nested_field.symbolize_keys!
        nested_field.delete(:action)
        is_saved = create_nested_field(custom_field, nested_field)
        custom_field.destroy and return unless is_saved
      end
    end
    custom_field
  end

  # editing the custom field which is already exist
  def edit_field(field_details)
    if field_details[:type] == "date" || field_details[:placeholder].present?
      field_details[:field_options] = {}
      field_details[:field_options][:date_only] = field_details[:date_only] if field_details[:type] == "date"
      field_details[:field_options][:placeholder] = field_details[:placeholder] if field_details[:placeholder].present?
    end
    field_details.except!(:type, :dom_type, :date_only, :placeholder)
    custom_field = @custom_field_obj.visible.find(field_details.delete(:id))
    nested_fields = field_details.delete(:levels)
    @invalid_fields.push(custom_field) and custom_field.errors.add(:base, I18n.t("custom_fields.data_source_edit")) and return if custom_field.field_type == 'custom_lookup' && Account.current.itam_asset_custom_lookup? && custom_field.field_options[:data_source] != field_details[:field_options]['data_source']
    @invalid_fields.push(custom_field) unless custom_field.update(edit_custom_field_permit_keys(field_details))
    if custom_field.field_type == "nested_field"
      (nested_fields || []).each do |nested_field|
        nested_field.symbolize_keys!
        nested_field[:action] ||= 'edit'
        action = nested_field.delete(:action)
        send("#{action}_nested_field", custom_field, nested_field)
      end
    end
    custom_field
  end

  def delete_field(field_details)
    f_to_del =@custom_field_obj.visible.find field_details[:id]
    if f_to_del
      f_to_del.update_attribute(:deleted, true)
      f_to_del.schedule_reset_job
    end
  end

  def create_nested_field(custom_field,nested_field)
    incorrect_data = (nested_field[:label].blank? || nested_field[:type].blank? || nested_field[:level].blank?)
    @invalid_fields.push(custom_field) and custom_field.errors.add(:base, I18n.t("custom_fields.incorrect_values")) and return false if incorrect_data
    nested_field.delete(:id)
    nested_field.delete(:position)
    ff_meta_data(nested_field,@parent.id)
    delete_msg = nested_field.delete(:deleted)
    nested_custom_field = custom_field.nested_fields.build(custom_nested_field_permit_keys(nested_field))
    nested_custom_field.name = field_name(nested_field[:name], nested_field[:label], custom_field.id)
    nested_custom_field.account = @account

    if nested_custom_field[:column_name].blank?
      nested_custom_field.errors.add(:base, delete_msg ? I18n.t("custom_fields.shortly_available") : I18n.t("custom_fields.limit_reached") )
      return false
    end
    is_saved = nested_custom_field.save
    @invalid_fields.push(nested_custom_field) unless is_saved
    is_saved
  end

  def edit_nested_field(custom_field, nested_field)
    nested_field.delete(:type)
    nested_field.delete(:position)
    nested_custom_field = custom_field.nested_fields.find(nested_field.delete(:id))
    @invalid_fields.push(custom_field) and return unless nested_custom_field.update(custom_nested_field_permit_keys(nested_field))
  end


  def delete_nested_field(custom_field,nested_field)
    nested_field = custom_field.nested_fields.find(nested_field[:id])
    if nested_field
      nested_field.update_attribute(:deleted, true) 
      nested_field.schedule_reset_job
    end
  end

  def field_name(name, label, parent_id)
    return name.split('_')[0...-1].push(parent_id).join('_') if name.present?

    fname = "#{label.strip.gsub(/\s/, '_').gsub(/\W/, '').downcase}"
    fname = fname.blank? ? "cf_#{(Time.now.to_f * 1000000).to_i.to_s}_#{parent_id}" : (fname =~ /^[0-9]/).present? ? "cf_#{fname}_#{parent_id}" : "#{fname}_#{parent_id}"
    fname
  end

	#  setting position based on parent association id and account id. Default field position will be  set first
  def set_position(custom_field_action,jsondata)
    field_data = ActiveSupport::JSON.decode jsondata
    field_data.each_with_index do |f_d, i|
      f_d.symbolize_keys!
        unless f_d[:position] && (f_d[:position] == (i+1))
          f_d[:position] = i+1
          f_d[:action] ||= custom_field_action
        end
        unless (default_action = f_d.delete(:action)).nil?
          send("#{default_action}_field", f_d)
        end
    end
  end

  #  collecting the  used colums which is already mapped to parent
  def get_used_columns(custom_fields,field_details)
    custom_fields.inject([]) do |result, field|
        result << field.column_name
        if field.field_type.to_sym == :nested_field
          result << field.nested_fields.map(&:column_name) 
          field_details[:deleted] = true if field.nested_fields.map(&:deleted).include?(true)  
        end
        field_details[:deleted] = true if field.deleted
        result.flatten.compact
     end  || []
  end

  private

  %w(field nested_field).each do |method_name|
    define_method "custom_#{method_name}_permit_keys" do |field_details|
      fields = instance_variable_get("@custom_#{method_name}_permit_keys")
      return field_details unless fields
      ActionController::Parameters.new(field_details).slice(*fields).permit!
    end
  end

  def edit_custom_field_permit_keys(field_details)
    custom_field_permit_keys(field_details)
  end
end
