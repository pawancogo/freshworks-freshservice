class Asset::CiExporter < Export::Exporter
  include Cmdb::CmdbHelper
  include FormatDates
  
  private

  def initialize(export_params)
    @column_types = []
    super export_params
    init_ci_type
    init_current_account
    set_current_user
    init_joins_and_condtions
  end

  def initialize_params
    super    
    @fields.merge!("used_by" => I18n.t("export_data.fields.ci.used_by_name")) if @fields.key?("used_by_email")
    @fields.merge!("agent_name" => I18n.t("export_data.fields.ci.managed_by_name")) if @fields.key?("managed_by_email")
  end

  def init_joins_and_condtions
    filter_hash = export_params[:data_hash].is_a?(Array) ? export_params[:data_hash] : JSON.parse(export_params[:data_hash]) rescue []
    filter_hash = [] if filter_hash.nil?
    ws_filter = filter_hash.find { |filter| filter['condition'] == 'workspace_id' }
    privileged_ws_ids = Cmdb::ExportCiRoleValidation.new.privileged_ws_ids
    if export_params[:export_mode].eql?("current_view")
      filter = @account.asset_filters.new(Cmdb::Filters::CustomAssetFilter::MODEL_NAME).deserialize_from_params(export_params)
      filter.construct_query_params
      @conditions = filter.sql_conditions
      if ws_filter.blank? # setting workspace condition to load only assets which belongs to workspace agent has export access
        @conditions[0] += (@conditions[0].present? ? 'AND workspace_id in (?)' : 'workspace_id in (?)')
        @conditions << privileged_ws_ids
      end
      @query_joins = filter.instance_variable_get(:@query_joins)
    else
      ci_type_ids = export_params[:subtree] ? @ci_type&.visible_subtree_ids : @ci_type&.id
      @conditions = ci_type_ids.nil? ? {} : { ci_type_id: ci_type_ids }
      @conditions[:workspace_id] ||= ws_filter ? ws_filter['value'].to_i : privileged_ws_ids
    end
  end

  def allowed_fields
    allowed = super
    allowed.merge!("used_by" => nil) if @fields.key?("used_by_email")
    allowed.merge!("agent_name" => nil) if @fields.key?("managed_by_email")
    allowed
  end

  def init_ci_type
    @account = Account.current
    @ci_type = @account.ci_types.find_from_cache({id: export_params[:ci_type_id]}) if export_params[:ci_type_id].present?
  end

  def form_headers
    xls_hash = @fields
    xls_hash.inject([]) do |results, (field_name, field_label)| 
      results << (field_name.eql?("levelfields") ? xls_hash["levelfields"].collect {|k,v| v} : xls_hash[field_name])
      results.flatten
    end
    delete_invisible_fields.collect {|item| 
      xls_hash[item] == nil ? strip_formula_injection(xls_hash["levelfields"][item]) : strip_formula_injection(xls_hash[item])
    }
  end

  def batch_process(headers, include_association = [:cmdb_ci_level_0_field, :cmdb_ci_level_1_field, :cmdb_ci_level_2_field, :cmdb_ci_level_3_field, :cmdb_ci_level_4_field])
    association_mapping = { "department_name" => :department, "used_by" => :user, "location_name" => :location, 
      "agent_name" => :agent, "calculate_depreciation" => :depreciation, "ci_type_name" => :ci_type, "group_name" => :group, "workspace_id" => :workspace }
    association_mapping.each { |key, val|  include_association << val if headers.include?(key) }
    @data = []
    @account.config_items.permissible(@current_user).active.joins(@query_joins).includes(include_association).where(@conditions).find_in_batches do |items|
      add_to_records(headers, items)
    end
  end

  def load_ci_type_fields
    @assoc_models = [:default_product, :default_vendor, :default_domain, :default_asset_state, :default_installed_machine, :default_aws_account, :default_aws_region, :default_health]
    levelfields_names = @fields['levelfields']
    conditions = fetch_conditions(levelfields_names)
    conditions.blank? ? [] : @account.ci_type_fields.
              select("id, name, field_type, table_name, column_name, col_type, field_options").
              includes(:nested_fields).
              where(conditions).# {:name => levelfields_names && levelfields_names.keys, :deleted => false},
              order("ci_type_id, position")
  end

  def load_column_types
    @ci_type_fields = load_ci_type_fields
    @fields.each do |k, _v|
      case k.to_sym
      when :levelfields
        @ci_type_fields.each do |field|
          if @assoc_models.include?(field.field_type.to_sym)
            @column_types << :string
          elsif field.field_type.to_sym.eql?(:nested_field)
            @column_types << :string
            field.nested_fields.each do |nf|
              @column_types << :string if @fields['levelfields'].key?(nf.name)
            end
          else
            fetch_col_type(field.col_type)
          end
        end
      when :calculate_depreciation
        @column_types << :float
      else
        @column_types << :string
      end
    end
  end

  def fetch_col_type(field_col_type)
    case field_col_type.to_sym
    when :bigint, :integer
      @column_types << :integer
    when :number
      @column_types << :float
    else
      @column_types << :string
    end
  end

  %w(csv xlsx).each do |method|
    define_method :"#{method}_export" do
      @records = export_data
    end
  end

  def get_fields_keys
    temp = @fields.keys
    temp[temp.index('levelfields')] = @fields['levelfields'].keys if @fields['levelfields']
    temp.flat_map { |i| i }
  end

  def export_fields
    csv_headers = Asset::FieldsWrapper.new.export_root_field_headers
    if @ci_type
      csv_headers << get_ci_export_fields(@ci_type).collect { |ff| { label: ff[:label], value: ff[:value], levels: (ff[:levels] || []), type: ff[:type] } }
      add_book_value_and_usage_type(csv_headers, @ci_type, @account)
    end
    csv_headers.flat_map { |i| i }
  end

  def fetch_conditions(levelfields)
    if @fields.include?("calculate_depreciation") && levelfields
      ["(field_type in ('default_cost', 'default_acquisition_date') and ci_type_id = ?) or name in (?) and deleted=false", @ci_type&.root_id, levelfields.keys]
    elsif levelfields
      ["name in (?) and deleted=false", levelfields.keys]
    elsif @fields.include?("calculate_depreciation")
        ["(field_type in ('default_cost', 'default_acquisition_date') and ci_type_id = ?)", @ci_type&.root_id]
    end
  end

  def check_and_create_export # overriding this method from Export::Exporter. Export is created in controller and id is passed in params
    if export_params[:export_id].nil?
      limit_data_exports
      create_export
    else
      @item = Account.current.data_exports.find_by(id: export_params[:export_id].to_i)
      if !@item
        error_message = "Asset export data not found - account ID: #{Account.current.id}, asset export ID: #{export_params[:export_id].to_i}"
        Rails.logger.error error_message
        raise error_message
      end
    end
  end

  def create_export
    @item = @current_account.data_exports.new(source: DataExport::EXPORT_TYPE[@export_type.to_sym], user_id: @current_user.try(:id), status: DataExport::EXPORT_STATUS[:started])
    options = export_options
    client_ip = options.delete(:client_ip)
    @item.options = options
    @item.client_ip = client_ip
    @item.save
  end

  def export_options
    Asset::AssetDataExport::AssetExportOptionsService.build_options(export_params)
  end

  #@fields = {"name"=>"Display Name", "ci_type_name"=>"CI Type", "levelfields"=>{"product_2"=>"Product", "vendor_2"=>"Vendor", ...}}
  #@headers = ["name", "ci_type_name", "product_2", "vendor_2", ...]
  def add_to_records(headers, items, conditions =[])
    load_column_types if @column_types.empty?
    levelfields_names = @fields['levelfields']
    asset_root_fields = Cmdb::CmdbConstants::ASSET_DEFAULT_ROOT_FIELDS.deep_dup.map { |field| { 'field_name' => field['field_name'], 'col_type' => field['col_type'], 'field_options' => field['field_options'] } }
    if items.length > 0
      @no_export_data = false
      items.each do |ci|
      begin
        c, cost, acq_date, depreciation_fields = [], nil, nil , nil
            root_field_values = Asset::Services::AssetData.new({asset: ci, fields: asset_root_fields, date_format: { format: :export_date_with_time }}).call
            @fields.each do |k,v|
              mapped_key = asset_root_fields.find { |field| field['field_name'] == k || field.dig('field_options', 'method_name') == k }&.dig('field_name')
            if k.eql?("levelfields")
              @ci_type_fields.each do |field|
                  (depreciation_fields ||= [] ) << field if ["default_cost", "default_acquisition_date"].include?(field.field_type)
                  next if (levelfields_names.nil? || !levelfields_names.include?(field.name))
                  if @assoc_models.include?(field.field_type.to_sym)
                    field_type = field.field_type
                    type_name = field_type.split("_").last if field_type["_aws_"].nil?
                    type_name = field_type[/aws_.*/] unless field_type["_aws_"].nil?
                    c << ci.send("#{type_name}_name")
                  elsif field.field_type.to_sym.eql?(:nested_field)
                    c << get_data(ci, field)
                    field.nested_fields.each do |nf|
                      c << get_data(ci, nf) if @fields['levelfields'].key?(nf.name)
                    end
                  elsif ["default_cost","default_cloud_cost"].include? (field.field_type)
                    cost = get_data(ci, field)
                    c << ( "%0.02f" % cost if cost.present?)
                  elsif field.field_type.to_sym.eql?(:custom_dropdown)
                    value = get_data(ci, field)
                    value = CGI.unescapeHTML(value) if value.present?
                    c << value
                  elsif field.field_type.to_sym.eql?(:custom_lookup)
                    c << get_value_by_lookup_field(field, get_data(ci, field))&.dig(:value)
                  else
                    c << (field.col_type.to_sym.eql?(:date) ? export_datetime_format(get_data(ci, field)) : get_data(ci, field))
                  end
              end
            elsif k.eql?("calculate_depreciation")
              (depreciation_fields || ci_type_fields).each do |field|
                cost ||= get_data(ci, field) if field.field_type == "default_cost"
                acq_date = export_datetime_format(get_data(ci, field)) if field.field_type == "default_acquisition_date"
              end
              c << calculate_book_value(ci.depreciation, cost, ci.salvage, acq_date)
            elsif root_field_values.key?(mapped_key)
              c << (root_field_values[mapped_key].is_a?(Hash) ? root_field_values[mapped_key][:value] : root_field_values[mapped_key])
            else
              c << ci.send(k)
            end
        end
        c = c.map { |value| escape_html(strip_formula_injection(value.to_s)) }
        @data << c
        rescue => e
          NewRelic::Agent.notice_error(e,{:custom_params => {:description => "Error occoured while exporting CI #{ci.id} for account #{@account.id}"}})
        end
      end
      generate_file_data
    end
  end

  def get_data(ci, field)
    data = ci.send(field.table_name.singularize).try(field.column_name)
  end

  def export_datetime_format(datetime)
    return "" if datetime.blank?
    return datetime.strftime("%F") if datetime.class == Date
    datetime.strftime("%F %R")
  end

  def build_file(file_string)
    file_path = create_and_zip_files(file_string)
    export_created_file(file_path)
  end

  def export_created_file(file_path)
    @item.file_created!
    build_attachment(file_path)
    remove_export_file(file_path)
  end

  def create_and_zip_files(files_meta)
    file_list = []
    format = export_params[:format].eql?('xls') ? 'xlsx' : export_params[:format]
    files_meta.map { |meta| file_list << create_file(format, meta[1], meta[0]) } # meta => [file_name_prefix, file_string]
    return file_list[0] if file_list.length == 1 # skip zip if only one file is generated
    zip_file_path = generate_file_path('zip')
    zip_files(zip_file_path, file_list)
    remove_zipped_files(file_list)
    zip_file_path
  end

  def zip_files(zip_file_path, file_list)
    Zip::File.open(zip_file_path, Zip::File::CREATE) do |zipfile|
      file_list.each do |file|
        zipfile.add(File.basename(file), file) { proc { true } }
      end
    end
  end

  def remove_zipped_files(file_list)
    file_list.each { |file| FileUtils.rm_f(file) }
  end

  def create_file(format, file_string, file_name_prefix = '')
    file_path = generate_file_path(format, file_name_prefix)
    if format.eql?('xlsx')
      file_string.serialize(file_path)
    else
      write_file(file_string, file_path)
    end
    file_path
  end

  def write_file(file_string, file_path)
    File.open(file_path , 'wb') do |f|
      f.write(file_string)
    end
  end

  def generate_file_path(format, name_prefix = '')
    output_dir = "#{Rails.root}/tmp/export/#{Account.current.id}/#{@export_type}"
    FileUtils.mkdir_p output_dir
    file_path = ( format == 'zip' ) ? "#{output_dir}/#{@export_type}_export_#{@current_account.id}_#{@current_user.id}.#{format}" : "#{output_dir}/#{name_prefix}.#{format}"
    file_path
  end

  def generate_csv_data(headers, data)
    file_string = CSVBridge.generate do |csv|
      csv << headers
      data.each { |row| csv << row }
    end
    file_string
  end

  def generate_xlsx_data(headers, data)
    xl_package = Axlsx::Package.new
    wb = xl_package.workbook
    wb.add_worksheet(name: 'Sheet_0') do |sheet|
      sheet.add_row headers
      data.each do |record|
        sheet.add_row record, types: @column_types
      end
    end
    xl_package
  end

  def generate_file_data
    headers = form_headers
    @records = []
    @data.each_slice(999999).with_index do |data, index|
      @records << ["#{@export_type}_export_#{@current_account.id}_#{@current_user.id}_#{index + 1}", send("generate_#{export_params[:format]}_data", headers, data)]
    end
    @records
  end
end
