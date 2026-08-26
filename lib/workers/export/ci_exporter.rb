class Workers::Export::CiExporter < Workers::Export::Exporter
  include Cmdb::CmdbHelper
  include FormatDates
  
  private

  def initialize(export_params)
    super export_params
    init_ci_type
  end

  def initialize_params
    super    
    @fields.merge!("used_by" => I18n.t("export_data.fields.ci.used_by_name")) if @fields.key?("used_by_email")
    @fields.merge!("agent_name" => I18n.t("export_data.fields.ci.managed_by_name")) if @fields.key?("managed_by_email")
  end

  def allowed_fields
    allowed = super
    allowed.merge!("used_by" => nil) if @fields.key?("used_by_email")
    allowed.merge!("agent_name" => nil) if @fields.key?("managed_by_email")
    allowed
  end

  def init_ci_type
    @account = Account.current
    @ci_type = @account.ci_types.find(export_params[:ci_type_id])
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

  def batch_process(headers, include_association = [])
    association_mapping = { "department_name" => :department, "used_by" => :user, 
      "agent_name" => :agent, "calculate_depreciation" => :depreciation, "ci_type_name" => :ci_type }
    association_mapping.each { |key, val|  include_association << val if headers.include?(key) }
    ci_type_ids = export_params[:subtree] ? @ci_type.subtree_ids : @ci_type.id
    @account.config_items.active.includes(include_association).where(ci_type_id: ci_type_ids).find_in_batches { |items| 
      add_to_records(headers, items) 
    }
  end

  def get_fields_keys
    temp = @fields.keys
    temp[temp.index('levelfields')] = @fields['levelfields'].keys if @fields['levelfields']
    temp.flat_map { |i| i }
  end

  def export_fields
    csv_headers = Itil::ItilModelExtension.ci_csv_headers
    csv_headers << get_ci_export_fields(@ci_type).collect { |ff| { :label => ff[:label], :value => ff[:value], :levels => (ff[:levels] || []) , :type => ff[:type] } }
    add_book_value_and_usage_type(csv_headers, @ci_type, @account)
    csv_headers.flat_map { |i| i }
  end

  def fetch_conditions(levelfields)
    if @fields.include?("calculate_depreciation") && levelfields
      ["(field_type in ('default_cost', 'default_acquisition_date') and ci_type_id = ?) or name in (?) and deleted=false", @ci_type.root_id, levelfields.keys]
    elsif levelfields
      ["name in (?) and deleted=false", levelfields.keys]
    elsif @fields.include?("calculate_depreciation")
        ["(field_type in ('default_cost', 'default_acquisition_date') and ci_type_id = ?)", @ci_type.root_id]
    end
  end

  #@fields = {"name"=>"Display Name", "ci_type_name"=>"CI Type", "levelfields"=>{"product_2"=>"Product", "vendor_2"=>"Vendor", ...}}
  #@headers = ["name", "ci_type_name", "product_2", "vendor_2", ...]
  def add_to_records(headers, items, conditions =[])
    levelfields_names = @fields['levelfields']
    conditions = fetch_conditions(levelfields_names)
    ci_type_fields = conditions.blank? ? [] : @account.ci_type_fields.select("id, name, field_type, table_name, column_name, col_type").
              includes(:nested_fields).
              where(conditions).#{:name => levelfields_names && levelfields_names.keys, :deleted => false},
              order("ci_type_id, position")
    assoc_models = [:default_product, :default_vendor, :default_domain, :default_asset_state, :default_installed_machine, :default_aws_account, :default_aws_region]
    if items.length > 0
      @no_export_data = false
      items.each do |ci|
      begin
        c, cost, acq_date, depreciation_fields = [], nil, nil , nil
            @fields.each do |k,v|
            if k.eql?("levelfields")
              ci_type_fields.each do |field|
                  (depreciation_fields ||= [] ) << field if ["default_cost", "default_acquisition_date"].include?(field.field_type)
                  next if (levelfields_names.nil? || !levelfields_names.include?(field.name))
                  if assoc_models.include?(field.field_type.to_sym)
                    field_type = field.field_type
                    type_name = field_type.split("_").last if field_type["_aws_"].nil?
                    type_name = field_type[/aws_.*/] unless field_type["_aws_"].nil?
                    c << escape_html(strip_formula_injection(ci.send("#{type_name}_name")))
                  elsif field.field_type.to_sym.eql?(:nested_field)
                    c << get_data(ci, field)
                    field.nested_fields.each do |nf|
                      c << get_data(ci, nf) if @fields['levelfields'].key?(nf.name)
                    end
                  elsif ["default_cost","default_cloud_cost"].include? (field.field_type)
                    cost = get_data(ci, field)
                    c << ( "%0.02f" % cost unless cost.blank?)
                  else
                    c << (field.col_type.to_sym.eql?(:date) ?  export_datetime_format(get_data(ci, field)) : get_data(ci, field))
                  end
              end
            elsif k.eql?("calculate_depreciation")
              (depreciation_fields || ci_type_fields).each do |field|
                cost ||= get_data(ci, field) if field.field_type == "default_cost"
                acq_date = export_datetime_format(get_data(ci, field)) if field.field_type == "default_acquisition_date"
              end
              c << calculate_book_value(ci.depreciation, cost, ci.salvage, acq_date)
            else
              c << (k.eql?("assigned_on") ? export_datetime_format(ci.send(k)) : escape_html(strip_formula_injection(ci.send(k).to_s)))
            end
        end
        @records << c
        rescue => e
          NewRelic::Agent.notice_error(e,{:custom_params => {:description => "Error occoured while exporting CI #{ci.id} for account #{@account.id}"}})
        end
      end
    end
  end

  def get_data(ci, field)
    data = ci.send(field.table_name.singularize).try(field.column_name)
    escape_html(strip_formula_injection(data))
  end

end