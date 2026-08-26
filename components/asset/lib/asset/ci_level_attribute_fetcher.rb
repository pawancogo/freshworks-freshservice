module Asset::CiLevelAttributeFetcher
  include Asset::CiTypeToAssetType
  include Asset::Error

  def get_warranty(entry, selection, ci)
    return nil if (!validate_custom_fields(selection) && ci)
    return 0 if (!validate_custom_fields(selection) && !ci) || entry.blank?
    val = entry.to_i
    return val < 0 ? 0 : (val > 120 ? 120 : val)
  end

  def load_nested_fields(field)
    load_field_choices(field, @nested_field_choices) 
    field.nested_fields.each { |nf| @field_map[nf.name] = nf  }
  end

  def set_product_vendor_attributes
    vendor_field_name = @validate_fields["default_vendor"]
    product_field_name = @validate_fields["default_product"]
    return if @format.present? && @data_hash[:level_field_attributes][product_field_name].blank? && @data_hash[:level_field_attributes][vendor_field_name].blank?
    vendor_name = @item_args[:level_field_attributes][vendor_field_name]
    product_id = @item_args[:level_field_attributes][product_field_name]
    raise @format.nil? ? (is_assets_enabled? ? "asset_type_product_mismatch" : "ci_type_product_mismatch") : 
                          "Product might be blank or associated with another #{I18n.t(ci_type_to_asset_type('cmdb.import.ci_type'))} for item : #{@item_args[:name]} " if product_field_name && product_id.blank?
    set_vendor(vendor_name, product_id, vendor_field_name)
  end

  def load_product_vendor(field,product_name = nil)
    @products_list ||= load_products({},product_name)
    @vendor_vs_products ||= load_vendor_vs_products
  end

  def get_choice(field,entry)
    all_choices = {}
    field.choices.each { |arr| all_choices[arr[0].downcase.strip] = arr[1]  }
    all_choices.include?(entry) ? all_choices[entry] : nil
  end

  def check_and_parse_date(field_obj,entry,ci)
    return entry if ["default_license_expiry_date","default_installation_date","default_acquisition_date","default_warranty_expiry_date"].include?(field_obj.field_type)
    return parse_date(field_obj,entry,ci)
  end

  def parse_date(selection,entry,ci)
    return nil if  (!validate_custom_fields(selection) || entry.blank? )
    return get_formatted_date(entry, selection.field_type.eql?('custom_date') ? selection.label : selection.field_type)
  end

  def get_formatted_date(date_arg, field_name)
    begin
      return get_formatted_date_for_import(date_arg, field_name) if @date_format.present? # @date_format will be present only for asset import
      parsed_date = Time.zone.parse(date_arg)
      raise StandardError.new('date_time_format_invalid') if parsed_date.present? && parsed_date.year&.to_s&.length != 4
      parsed_date
    rescue ArgumentError => e
      begin
        parsed_date = Time.zone.parse(DateTime.strptime(date_arg, Cmdb::ConfigItem::DATE_FORMAT_FOR_RESQUE[2]).to_fs(:db))
        raise StandardError.new('date_time_format_invalid') if parsed_date.present? && parsed_date.year&.to_s&.length != 4
        parsed_date
      rescue => exc
        nil
      end
    rescue Asset::Error::DateFormatError => e # to capture date format error in asset import and show error message in import error report
      raise e
    rescue Exception => err
      nil
    end
  end

  def get_formatted_date_for_import(date_arg, field_name)
    begin
      return nil if date_arg.blank?
      date_arg = date_arg.strip
      return get_formatted_date_for_date_only_field(date_arg, field_name) if field_name == 'default_end_of_life'
      date_arg = "#{date_arg} 00:00" if date_arg.split(' ').length == 1 # set time to midnight when time field is not available
      date_arg = date_arg.split('/').join('-') if date_arg.include? '/' # if date_arg is in format eg. DD/MM/YYY, change to DD-MM-YYYY
      raise Asset::Error::DateFormatError.new(field_name, Cmdb::ConfigItem::DATE_FORMAT_FOR_ERROR_MSG[@date_format], 'date_time_format_invalid') if Cmdb::ConfigItem::DATE_TIME_REGEX[@date_format].match(date_arg).nil?
      Time.zone.parse(DateTime.strptime(date_arg, @date_format).to_fs(:db))
    rescue ArgumentError
      raise Asset::Error::DateFormatError.new(field_name, Cmdb::ConfigItem::DATE_FORMAT_FOR_ERROR_MSG[@date_format], 'date_time_format_invalid')
    end
  end

  def get_formatted_date_for_date_only_field(date_arg, field_name) # For Date only field in import , currently it is handled for end of life field
    begin
      date_arg = date_arg.split('/').join('-') if date_arg.include? '/' # if date_arg is in format eg. DD/MM/YYY, change to DD-MM-YYYY
      raise Asset::Error::DateFormatError.new(field_name, Cmdb::ConfigItem::DATE_ONLY_FORMAT_FOR_ERROR_MSG[@date_only_format], 'date_time_format_invalid') if Cmdb::ConfigItem::DATE_FORMAT_FOR_EOL_REGEX[@date_only_format].match(date_arg).nil?
      Date.strptime(date_arg, @date_only_format).to_fs(:db)
    rescue ArgumentError
      raise Asset::Error::DateFormatError.new(field_name, Cmdb::ConfigItem::DATE_ONLY_FORMAT_FOR_ERROR_MSG[@date_only_format], 'date_time_format_invalid')
    end
  end

  def load_serial_number_for_cis(hash = {})
    @account.ci_level_0_fields.select('id,config_item_id,string_ci_02').where(ActiveRecord::Base.send(:sanitize_sql_array, ["#{Cmdb::CiLevel_0Field.serial_number_table_column} is not null
    	and cmdb_ci_level_0_fields.roots_ref_id= ? ", Cmdb::CmdbConstants::CI_TYPES[:hardware]])).find_each(batch_size: 500) { |ci|
    		key = ci.string_ci_02.downcase.strip
        hash[key] = (hash[key] || []) << ci.config_item_id
    }
    hash
  end

  def load_computer_items(hash = {})
    @account.config_items.where("ci_type_id in (?)", @account.ci_types.computer.subtree_ids).each { |ci|
      hash[ci.name.downcase.strip] = {:id => ci.id, :display_id => ci.display_id} unless hash.include?(ci.name.downcase.strip) }
    hash
  end

  def load_aws_instances
    @unique_aws_field = @ci_type.unique_field
    return nil unless @unique_aws_field
    unique_field_vs_id = {}
    @account.config_items.joins("INNER JOIN #{@unique_aws_field.table_name} on cmdb_config_items.account_id=#{@unique_aws_field.table_name}.account_id and cmdb_config_items.id=#{@unique_aws_field.table_name}.config_item_id").
      select("cmdb_config_items.id as `id`, #{@unique_aws_field.table_name}.#{@unique_aws_field.column_name} as `field_name`").
      where(["#{@unique_aws_field.table_name}.#{@unique_aws_field.column_name} is not null and cmdb_config_items.ci_type_id in (?) ", @ci_type.path.from_depth(2).map(&:id)]).
      find_each(batch_size: 500) do |ci|
        unique_field_vs_id[ci.field_name.downcase.strip] = ci.id
      end
    unique_field_vs_id
  end

  def get_domain(entry)
    if @format.nil? #Handling import
      @domain_name_vs_id ||= @account.domains.each_with_object({}){ |d,r| r[d[:name].downcase]=d[:id] }
      return (@domain_name_vs_id[entry.downcase] || nil)
    else #Handling mobile
      @account.domains.find_by(name: entry).try(:id)
    end
  end

  def create_product(ci_type, entry)
    begin      
      product = @account.itil_products.find_by(name: entry)
      return nil if product
      product = ci_type.products.build({ :name => entry})
      product.save!
      if @format.nil?
        @products_list[product.name.downcase] = product.id
      end
      product.id
    rescue => err
      NewRelic::Agent.notice_error(err)
      nil      
    end
  end

  def get_match_by_field_map(hash ={})
    @account.config_items.where(ActiveRecord::Base.send(:sanitize_sql_array, ["roots_ref_id = ? and #{@match_by_field} is not null", @ci_type.root.ref_id])).select("#{@match_by_field}, id").each do |ci|
      key = ci.send(@match_by_field).downcase.strip
      hash[key] = (hash[key] || []) << ci.id if key.present?
    end
    hash
  end

  def get_product(ci_type, entry)
    if @format.nil?
      @products_list.include?(entry.downcase) ? @products_list[entry.downcase] : create_product(ci_type, entry)
    else
      product = @account.itil_products.find_by(category_id: ci_type.root_id, name: entry)
      product.present? ? product.id : create_product(ci_type, entry)
    end
  end

  private

  def set_vendor(vendor_name, product_id, vendor_field_name)
    unless vendor_name.blank?
      if (@format.nil? && @vendors_list.include?(vendor_name.downcase))
        vendor_id = @vendors_list[vendor_name.downcase]
        check_prod_vendor_assoc = true
      elsif itil_vendor = @account.itil_vendors.find_by(name: vendor_name)
        vendor_id = itil_vendor.id
        check_prod_vendor_assoc = true
      else
        vendor_id = create_vendor({:name => vendor_name})
        check_prod_vendor_assoc = false
      end

      create_product_vendor_association(product_id, vendor_name, vendor_id) unless (check_prod_vendor_assoc && product_vendor_association_exists?(product_id, vendor_id))

      @item_args[:level_field_attributes].merge!({vendor_field_name => vendor_id}) if vendor_id
    end
  end

  def create_product_vendor_association(product_id, vendor_name, vendor_id)
    begin
      return nil unless vendor_id
      product_vendor = @account.itil_product_vendors.build({:product_id => product_id, :vendor_id => vendor_id, :price => 0})
      product_vendor.save!
      if @format.nil?
        @vendor_vs_products[vendor_id] = [] unless  @vendor_vs_products[vendor_id]
        @vendor_vs_products[vendor_id] << product_id
        @vendors_list[vendor_name.downcase] = vendor_id
      end
      vendor_id
    rescue => err
      NewRelic::Agent.notice_error(err)
      nil
    end
  end

  def load_field_choices(field, field_choice_hash)
    field_choice_hash.merge!({field.name => field.nested_choices_hash})
  end

  def load_products(hash = {},product_name = nil)
    products = @account.itil_products.where(category_id: @ci_type.root_id)
    products = products.where(name: product_name) if product_name.present?
    products.each { |product|
      hash[product.name.downcase.strip] = product.id 
    }
    hash
  end

  def load_vendor_vs_products(hash = {})
    product_vendor_list = @account.itil_product_vendors.where("product_id in (?)", @products_list.values).select("distinct vendor_id")
    filtered_vendors = @account.itil_vendors.where(["id in (?)",product_vendor_list.map(&:vendor_id)]).includes(:product_vendors)
    filtered_vendors.each do |vendor|
      hash[vendor.id] = vendor.product_vendors.map(&:product_id)
      @vendors_list[vendor.name.downcase.strip] = vendor.id
    end
    hash
  end

  def create_vendor(params)
    begin
      vendor = @account.itil_vendors.build(params)
      vendor.save(:validate => false)
      @vendors_list[vendor.name.downcase] = vendor.id
      vendor.id      
    rescue => err
      NewRelic::Agent.notice_error(err)
      nil      
    end
  end

  def product_vendor_association_exists? product_id, vendor_id
    if @format.nil?
      @vendor_vs_products.key?(vendor_id) && @vendor_vs_products[vendor_id].include?(product_id)
    else
      @account.itil_product_vendors.exists?(product_id: product_id, vendor_id: vendor_id)
    end
  end
end
