module Catalog::FormservMethods
  include Catalog::PlaceholderValidation

  private
	def fetch_fields item, all_fields = false
      fields = []
      (all_fields ? item.catalog_item_fields : item.visible_fields).includes([:nested_fields, {picklist_values: {sub_picklist_values: [:sub_picklist_values]}}]).each do |item_field|
        field = item_field.as_json(tailored_json: true, root: false, except: [:col_type, :description, :item_id])
        field.symbolize_keys!
        field[:type] = fetch_type(field[:field_type].to_sym)
        field[:field_options] ||= {}
        field[:form_id] = item.id
        field[:field_options][:visible_in_portal] = field[:visible_in_portal].to_s
        field[:custom] = true
        field[:placeholder] = field[:field_options]["placeholder"]
        field[:choices] = []
        case field[:field_type]
        when "custom_number"
          field[:type] =  fetch_type(:custom_big_number)
        when "custom_date"
          field[:type] = fetch_type(:custom_date_time)
          field[:field_options][:date_only] = field[:field_options]["date_only"].to_s if field[:field_options]["date_only"]
        when "custom_dropdown"
          field[:choices] = item_field.picklist_values.as_json(root: false, except: [:pickable_id, :pickable_type])
        when "nested_field"
          field[:type] = fetch_type(:custom_dropdown)
          field[:field_options][:dependent] = "true"
          field[:choices] = []
          item_field.picklist_values.each do |value|
            choice = value.as_json(root: false, except: [:pickable_id, :pickable_type])
            choice[:dependent_ids] = {}
            choice[:dependent_ids][:choice] = value.sub_picklist_values.map(&:id)
            field[:choices] << choice
          end
          #level two and three
          nested_fields = item_field.nested_fields
          field[:fields] = [render_nested_level(item.id,item_field.picklist_values, nested_fields.first, item_field.level_three_present)]
          field[:fields][0][:fields] = [render_nested_level(item.id,item_field.picklist_values.flat_map(&:sub_picklist_values), nested_fields.last)] if item_field.level_three_present
        end
        field.delete :field_type
        field[:nodegroup_skip] = item_field.nodegroup_skip
        fields << field
      end
      fields
  	end

  	# def loaner_fields form_id
   #    [ 
   #      {label: 'location'.freeze, type:  fetch_type(:custom_dropdown), custom: false, name: "location_id".freeze, link: "/$key1/catalog/items/$key2/locations", field_class: :default_fields, form_id: form_id, field_options: {}}, #revisit link with UI rsrc
   #      {label: 'from'.freeze, type: fetch_type(:custom_date_time), custom: false, name: "from_date".freeze,  required: true, field_options: {'step':'00:30','twenty_four_hr_format':'false'}, field_class: :default_fields, form_id: form_id},#first_option, last_option
   #      {label: 'to'.freeze, type: fetch_type(:custom_date_time), custom: false, name: "to_date".freeze, required: true, field_options: {'step':'00:30','twenty_four_hr_format':'false'}, field_class: :default_fields, form_id: form_id}
   #    ]    
   #  end

   #  def permanent_fields form_id
   #    [
   #      {label: 'quantity'.freeze, name: 'quantity'.freeze, type: fetch_type(:custom_number), custom: false,  field_class: :default_fields, form_id: form_id, field_options: {}} 
   #    ]
   #  end

    def fetch_type type
      Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[type]
    end

    def render_nested_level form_id,p_values, nested_field, level_three_present = false
      n_hash = nested_field.as_json(root: false, tailored_json: true, except: [:description,:level]) 
      n_hash[:type] = fetch_type(:custom_dropdown)
      n_hash[:field_options] = {dependent: "true"}
      n_hash[:form_id] = form_id
      n_hash[:placeholder] = nil
      n_hash[:choices] = []
      n_hash[:fields] = []
      p_values.each do |value|
        value.sub_picklist_values.each do |sub_value|
          choice = sub_value.as_json(root: false, tailored_json: true)
          choice[:dependent_ids] = {choice: nil}
          if nested_field.level == 2 && level_three_present
            choice[:dependent_ids][:choice] = sub_value.sub_picklist_values.map(&:id) 
          end
          n_hash[:choices] << choice
        end
      end
      n_hash
    end

    def get_fields(item, support = false)
      return [] unless item
      return support ? item.fs_portal_visible_fields : item.fs_visible_fields
    end

    def load_fields(loc = false, support = false, filter_archived = false)
      item = @item || (@requested_item.try :item)
      @custom_fields = [] and return unless item
      @custom_fields = support ? item.fs_portal_visible_fields : filter_archived ? item.fs_visible_fields : item.fs_active_fields
      formserv_fields
      load_locations if flash[:preview] || params[:preview] == "true".freeze || loc
    end

    def formserv_fields
        @fields_with_invalid_placeholders = []
        @custom_fields.each do |cf|
          # Convert regex validation_constraint back to original format
          cf.revert_regex_validation_constraint_to_original if cf.regex_validation_field?
          @fields_with_invalid_placeholders << cf.name if account.service_catalog_custom_validation? && cf.custom_validation_field? && field_has_invalid_placeholders?(cf, @item)
          next unless cf.lookup_field? || cf.has_section? || cf.multi_lookup_field? || cf.attachment_field? || cf.formula_field?
          if cf.has_section?
            cf.fields.each do |sec_field|
              # Convert regex validation_constraint back to original format for section fields
              sec_field.revert_regex_validation_constraint_to_original if sec_field.regex_validation_field?
              @fields_with_invalid_placeholders << sec_field.name if account.service_catalog_custom_validation? && sec_field.custom_validation_field? && field_has_invalid_placeholders?(sec_field, @item)
              sec_field.field_options['conditions'] = deserialize_conditions(sec_field) if sec_field.lookup_field? || sec_field.multi_lookup_field?
              sec_field.field_options['allowed_file_types'] = sec_field.deserialize_file_types if sec_field.attachment_field?
              convert_formula_expr_to_liquid(sec_field) if sec_field.formula_field?
            end
          elsif cf.attachment_field?
            cf.field_options['allowed_file_types'] = cf.deserialize_file_types
          elsif cf.formula_field?
            convert_formula_expr_to_liquid(cf)
          else
            cf.field_options['conditions'] = deserialize_conditions(cf)
          end
          # Deserialize reference conditions only for derived lookup and multi-lookup fields
          cf.reference['field_options']['conditions'] = deserialize_conditions(cf, cf.reference.dig('field_options')) if cf.derived && cf.reference&.dig('field_options').present? && (cf.lookup_field? || cf.multi_lookup_field?)
        end
    end

    def field_has_invalid_placeholders?(field, catalog_item)
      expr = field.field_options&.dig('validation_constraint')
      result = validate_service_catalog_placeholders(
        expr: expr,
        catalog_item_id: catalog_item.id
      )
      !result[:success]
    end

    def deserialize_file_types(custom_field)
      file_types = custom_field.field_options['allowed_file_types']
      file_types = case file_types
      when String
        JSON.parse(file_types)
      when Array
        file_types
      else
        []
      end
      file_types.map(&:strip).map(&:downcase).uniq
    end

    def deserialize_conditions(custom_field, field_options_override = nil)
      conditions = (field_options_override || custom_field.field_options).dig('conditions')
      conditions = conditions.instance_of?(String) ? JSON.parse(conditions) : []
      if conditions.is_a?(Hash)
        conditions.each do |_k, user_conditions|
          sanitize_cond_names(user_conditions)
        end
      else
        sanitize_cond_names(conditions)
      end
    end

    def convert_formula_expr_to_liquid(custom_field)
      expr = custom_field.field_options['expr'] || custom_field.field_options[:expr]
      return if expr.blank?

      # Convert Formserv #{...} format to frontend {{...}} format
      converted_expr = expr.gsub(::FormService::Formula::FieldConstants::EVALSERV_FORMAT_REGEX, '{{\1}}')
      custom_field.field_options['expr'] = converted_expr if custom_field.field_options.key?('expr')
      custom_field.field_options[:expr] = converted_expr if custom_field.field_options.key?(:expr)
    end

    def sanitize_cond_names(conditions)
      conditions.each do |condition|
        Sharding.run_on_replica do
          case condition['name']
          when 'department_id'
            department = account.departments.find_by(id: condition['value'])
            condition['display_name'] = department&.name
          end
        end
      end
    end

    def account
     @current_account ||= Account.current
    end
end
