class Itil::CustomReports::Transform::ItilCustomField

  include Itil::CustomReports::Constants::ReportConstants
  # INPUT:
  # Type  1 (pre-transform) : args is an array of hash to be converted
  # [ {:name => "test_dropdown_1",:picklist_value => "First Choice"},{:name => "test_dropdown_1",:picklist_value => "Second Choice"},..]
  # Type  2 (post-transform) : args is the hash to be converted 
  # {:string_ch_01 =>  12 , :string_ch_02 => 14}
  # OUTPUT:
  # Type  1 (pre-transform) : need picklist_id 
  # [ {:name => "test_dropdown_1",:picklist_value => "First Choice",:picklist_id => 12}
  # Type 2 (post-transform) : need picklist_value
  # {:string_ch_01 => "First Choice" , :string_ch_02 => "Category 1"}
  # options[:field_name_as_key] differentiates this!
  # also converts {"cust_drop_1":1} to {"cust_drop_1":"choice1"} if options[:reverse] is true
  def initialize(module_fields,args, module_name, options = {})
    @module = module_name
    @custom_field_hash = args.dup
    @custom_field_hash.map{|i| i.stringify_keys!} if @custom_field_hash.is_a?(Array)
    @reverse = options[:reverse]
    @module_fields = module_fields
    unless @reverse
      @field_name_as_key = options[:field_name_as_key] || false
      
      @cust_field_name_vs_column_name = {}
      @cust_field_name_vs_field_type  = {}
      
      @module_fields.each do |cf|
        if ALLOWED_C_FIELDS_FOR_TABLE.include?(cf.field_type.to_sym)
            @cust_field_name_vs_column_name.merge!({ cf.name => (category_field?cf) ? cf.name : cf.column_name})
            @cust_field_name_vs_field_type.merge!({ cf.name => cf.field_type})
        end
      end
    end
  end

  def transform
    unless @reverse # val -> id conversion
      # result = dropdown_fields_to_picklist_id_hash
      # result.merge!(nested_fields_to_picklist_id_hash)
      # result.merge!(map_other_allowed_report_fields)
      # result.delete_if { |k, v| v.nil? }
      (dropdown_fields_to_picklist_id_hash + nested_fields_to_picklist_id_hash).map{|i| i.symbolize_keys!}
    else # id -> val conversion
      picklist_ids = @custom_field_hash.values
      picklist_ids_vs_values = Hash[Itil::PicklistValue.where(account_id: Account.current.id,id: picklist_ids).map {|o| 
        [o.id, o.value]
      }]
      result = Hash[@custom_field_hash.map { |cf_name, picklist_val_id|  
        [cf_name, picklist_ids_vs_values[picklist_val_id]]
      }]
    end
  end
  
  private

  def map_other_allowed_report_fields
    coltypes = Itil::CustomReports::Constants::ReportConstants::NON_PICKABLE_CUSTOM_FIELDS
    alias_map = @cust_field_name_vs_column_name.select { |field_name, column_name|
      @cust_field_name_vs_field_type.select { |field_name, field_type|
    coltypes.include?(field_type.to_sym) }.keys.include?(field_name) }
    report_fields_hash = alias_map.inject({}) do |hash, (cf_alias, col_name)|
      if @field_name_as_key
        hash[cf_alias] = @custom_field_hash.select {|k,v| k == cf_alias}.values.first
      else
        hash[col_name] = @custom_field_hash.select {|k,v| k == cf_alias}.values.first
      end
      hash
    end
  end

  def dropdown_fields_to_picklist_id_hash result_arr=[]
    dropdown_fields = @module_fields.select {|f| f.field_type == "custom_dropdown" }
    dropdown_fields_hash = dropdown_fields.inject({}) do |hash, dd_field|
      picklist = dropdown_or_level_1_picklist(dd_field)
      if @field_name_as_key
        picklist.each {|pick_obj| @custom_field_hash.each{|i| result_arr << i.merge("pickable_id" => pick_obj.id) if i["name"] == dd_field.name && i["pickable_value"] == pick_obj.value}}
      else
        hash.merge!(dd_field.column_name => (picklist ? picklist.id : nil))
      end
    end
    result_arr
  end

  def dropdown_or_level_1_picklist field, cf_arr=[], result_arr=[]
    @custom_field_hash.each{|i| cf_arr << i if i["name"] == (field.name)}
    picklist_vals = (category_field?field) ? Account.current.category_picklist_values : field.picklist_values
    cf_arr.each {|cf_hash| picklist_vals.each {|r| result_arr << r if r.value == cf_hash["pickable_value"]} if cf_hash["pickable_value"]}
    result_arr 
  end

  def nested_fields_to_picklist_id_hash result_arr=[]
    nested_fields = @module_fields.select {|f| ["nested_field","default_category"].include?f.field_type }
    nested_field_hash = {}
    nested_fields.each do |n_field|

      level_1_picklist = dropdown_or_level_1_picklist(n_field)
      
      # Level 1
      if @field_name_as_key 
          level_1_picklist.each {|pick_obj| @custom_field_hash.each{|i| result_arr << i.merge("pickable_id" => pick_obj.id) if i["name"] == n_field.name && i["pickable_value"] == pick_obj.value}}
      else
        nested_field_hash[n_field.column_name] = (level_1_picklist ? level_1_picklist.id : nil)
      end

      child_level_names = n_field.nested_fields.map(&:name)
      child_level_names_vs_column_names = category_field?(n_field) ? Hash[*n_field.nested_fields.map{ |nf| [nf.name, nf.name]}.flatten] : Hash[*n_field.nested_fields.map{ |nf| [nf.name, nf.column_name]}.flatten]
      child_level_names_vs_field_types = Hash[*n_field.nested_fields.map{ |nf| [nf.name, "nested_field"]}.flatten]
      @cust_field_name_vs_column_name.merge!(child_level_names_vs_column_names)
      @cust_field_name_vs_field_type.merge!(child_level_names_vs_field_types)

      next if child_level_names.empty?
      level2_arr=[]
      level3_arr=[]
      @custom_field_hash.each{|i| level2_arr << i if child_level_names.first.eql?(i["name"])}
      @custom_field_hash.each{|i| level3_arr << i if child_level_names.last.eql?(i["name"])}
      # itil_nested_level_2_name_to_value = @custom_field_hash.select {|k,v| k == child_level_names.first }
      # itil_nested_level_3_name_to_value = @custom_field_hash.select {|k,v| k == child_level_names.last  }

      # next if itil_nested_level_2_name_to_value.empty? || itil_nested_level_3_name_to_value.empty?
      # next if level2_arr.empty? || level3_arr.empty?
      
      # Level 2
      if level2_arr.present? and level_1_picklist.present?
        
        level_2_picklist = []
        level_1_picklist.each do |level_1|
          level_1.sub_picklist_values.each do |sub_pick| 
            level2_arr.each do |level_2|
            level_2_picklist << sub_pick  if sub_pick.value.eql?level_2["pickable_value"]
            end
          end
        end

        if @field_name_as_key

          level_1_picklist.each do |l1p|
            l1p.sub_picklist_values.each do |sub_pick| 
              level2_arr.each do |level_2|
                result_arr << level_2.merge!("pickable_id" => sub_pick.id) if sub_pick.value == level_2["pickable_value"]
              end
            end
          end
         
        else
          nested_field_hash[@cust_field_name_vs_column_name[child_level_names.first]] = (level_2_picklist ? level_2_picklist.id : nil)
        end
      end

      # Level 3
      if level3_arr.present? and level_2_picklist.present?

        if @field_name_as_key

          level_2_picklist.each do |l2p|
            l2p.item_picklist_values.each do |sub_pick|
              level3_arr.each do |level_3|
                result_arr << level_3.merge!("pickable_id" => sub_pick.id) if sub_pick.value == level_3["pickable_value"]
              end
            end
          end

        else
          nested_field_hash[@cust_field_name_vs_column_name[child_level_names.last]] = (level_3_picklist ? level_3_picklist.id : nil)
        end
      end

    end
    nested_field_hash
    return result_arr
  end
end
# yeah, requires refactoring.
