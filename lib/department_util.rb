module DepartmentUtil

  include ImportCsvUtil

  DEPARTMENT_IMPORT_FIELDS = { department_name: 'itil.departments.name',
                               head_id: 'itil.departments.department_head',
                               prime_user_id: 'itil.departments.prime_user',
                               description: 'itil.departments.description',
                               domain_names: 'integrations.whmcs.domains' }

  DEPARTMENT_FIELDS_NAME_MAPPING = { name: :department_name,
                                     description: :description,
                                     domain_names: :domain_names,
                                     head_name: :head_id,
                                     prime_user_name: :prime_user_id }

	def dep_hash(ids = {})
        if department_search_enabled?  
          { :domtype => "autocompelete_select", :data_url => search_autocomplete_departments_path, 
          	:init_selection => department_names(ids)} 
        else
          @department_list ||= Itil::Department.get_departments.collect { |dept| [dept[0], dept[1]] }
          { :choices => @department_list }
      	end
    end

    def department_names(ids)
	    Itil::Department.get_departments_by_ids(ids.join(',')).collect { |u| {id: u[0], name: u[1]}} unless ids.blank? or ids.flatten.blank?
    end

  def transform_fields_for_mapping
    msp_enabled = Account.current.features_included?(:msp_plugin)
    Account.current.department_form_from_cache.active_fields.map do |dep_field|
      if dep_field.custom?
        {name: dep_field.name, label: dep_field.label, required: dep_field.required }
      else
        fld_name = DEPARTMENT_FIELDS_NAME_MAPPING[dep_field.name.to_sym]
        label = DEPARTMENT_IMPORT_FIELDS[fld_name]
        imp_fld_label_msp_check = ( msp_enabled && (dep_field.name == "name" || dep_field == "head_name")) ? label + "_msp" : label
        { name: fld_name, label: I18n.t(imp_fld_label_msp_check), required: dep_field.required }
      end
    end
  end
end