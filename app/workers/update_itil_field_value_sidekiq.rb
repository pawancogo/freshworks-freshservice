class UpdateItilFieldValueSidekiq < BaseWorker
include Cache::Memcache::Itil::CustomField

	sidekiq_options queue: :itil_field_update

		MODELS = {
		problem: Itil::ProblemCustField,
		change: Itil::ChangeCustField,
		release: Itil::ReleaseCustField
	}

	def perform(args)
		account = Account.current
		field_names, nested_date_drop_fields, update_criteria, additional_data_criteria, conditions, additional_data_conditions, central_push_arr = [], [], [], [], [], [], []
		module_type = args[:mod].gsub("_field","")
		field_table = MODELS[module_type.to_sym]
		preload_assoc = [:nested_fields, :workspace_field_mappings]
		custom_fields = account.send("#{module_type}_fields").preload(preload_assoc).where(id: (args[:custom_field_ids] || args[:custom_field_id]))
		nested_fields = account.send("#{module_type}_nested_fields").where(id: args[:nested_child_ids], deleted: true)
		workspace = Account.current.workspaces_from_cache_by_display_ids[args[:workspace_id].to_i]
		ws_scope = (workspace.present? && !workspace.global_workspace?) ? " (itil_#{module_type.pluralize}.workspace_id=#{workspace.display_id}) and " : ''
		custom_fields.each do |field|
			itil_central_custom_fields_hash(field, central_push_arr)
			field.destroy and next if module_type == 'change' && field.content_field?
			if field.all_multi_select_field? && module_type == "change"
				condition = "#{ws_scope} JSON_EXTRACT(`multi_dropdown_data`, '$.#{field.column_name}') IS NOT NULL AND #{Itil::ChangeMsValue.table_name}.account_id=#{account.id}"
				options_hash = { exec_method_name: {nullify_and_sync_analytics_fields: [central_push_arr]}, exec_method_relation: module_type, exec_method_class: Itil::Change, select: %w[id change_id]}
				Itil::ChangeMsValue.joins(:change).update_all_in_batches("multi_dropdown_data = JSON_REMOVE(multi_dropdown_data, '$.#{field.column_name}') ", condition, options_hash)
				field.destroy
				next
			elsif field.lookup_field? && module_type == "change"
				col_array = [field.prefered_ff_col]
				criteria = get_default_value(col_array, field.dom_type)
				additional_data_criteria.concat(criteria[0])
				additional_data_conditions.concat(criteria[1])
				field_names << field.name
			elsif field.global_field?
				criteria = get_default_value(get_col_array(field, module_type, nested_date_drop_fields), field.dom_type)
				additional_data_criteria.concat(criteria[0])
				additional_data_conditions.concat(criteria[1])
				field_names << field.name if field.is_dropdown_or_nested_field?
			else
			  criteria = get_default_value(get_col_array(field, module_type, nested_date_drop_fields), field.dom_type)
			  update_criteria.concat(criteria[0])
				conditions.concat(criteria[1])
				field_names << field.name if field.is_dropdown_or_nested_field?
			end
      delete_formserv_field(workspace, field.id) if field.destroy && module_type == 'problem' && formserv_writes_enabled?
		end
		nested_fields.each do |fld|
			central_push_arr << custom_field_hash(fld)
			col_arry = [fld.column_name]
			nested_date_drop_fields << [( fld.global_field? ? "itil_#{module_type}_additional_data.#{fld.column_name}" : "itil_#{module_type}_cust_fields.#{fld.column_name}" )]
			criteria = get_default_value(col_arry, fld.dom_type)
			if fld.global_field?
				additional_data_criteria.concat(criteria[0])
				additional_data_conditions.concat(criteria[1])
			else
				update_criteria.concat(criteria[0])
				conditions.concat(criteria[1])
			end
			fld.destroy
		end
		# after join update criteria for a checkbox, a dropdown and a dependant in problems becomes ,
	    # boolean_pr_01 = 0, string_pr_01 = NULL, string_pr_02=NULL, string_pr_03 = NULL, string_pr_04 = NULL
		# and the select condition for a checkbox, a dropdown and a dependant in problems becomes , 
		# boolean_pr_01 != 0 OR string_pr_01 is not NULL  OR ffs_02 is not NULL OR string_pr_03 is not NULL OR string_pr_04 is not NULL
		options_hash = { exec_method_name: {nullify_and_sync_analytics_fields: [central_push_arr]},
	      				 exec_method_relation: module_type,exec_method_class: Object.const_get("Itil::#{module_type.titleize}"), 
	      				 select: ["#{field_table.table_name}.id","#{module_type}_id"] }
		field_table.joins(module_type.to_sym).update_all_in_batches(update_criteria.join(","), "#{ws_scope} (#{conditions.join(' OR ')})", options_hash) if update_criteria.present?
		if additional_data_criteria.present?
			options_hash = { exec_method_name: {nullify_and_sync_analytics_fields: [central_push_arr]}, exec_method_relation: module_type, exec_method_class: Object.const_get("Itil::#{module_type.titleize}"), select: ["id" , "#{module_type}_id"]}
			Itil.const_get("#{module_type.capitalize}AdditionalData").joins(module_type.to_sym).update_all_in_batches(additional_data_criteria.join(","), "#{ws_scope} (#{additional_data_conditions.join(" OR ")})", options_hash)
		end
		send(:"clear_#{module_type}_fields_cache")
		Itil::CustomFormField.delete_from_custom_filter(Account.current.send("#{module_type}_filters"),
			nested_date_drop_fields) if nested_date_drop_fields.present?
		Itil::CustomFormField.deactivate_widgets(field_names,
			module_type.to_sym) if field_names.present? && account.custom_dashboard_enabled?
	end

def itil_central_custom_fields_hash(field, fields_arr)
	fields_arr << custom_field_hash(field)
	return unless field.nested_field?
		field.nested_fields.map do |nf|
			fields_arr << custom_field_hash(nf)
		end
end

def custom_field_hash(field)
	{ name: field.name[0..(field.name.rindex('_') - 1)], column: field.column_name, value: nil, type: field.field_type&.sub('custom_', ''), label: field.label.presence || '' }
end

	def get_default_value(col_array,dom_type)
	    update_criteria = [[],[]]
	    col_array.each do |column_name|
	   		if dom_type.eql?("checkbox".freeze)
	      		update_criteria[0] << "#{column_name} = 0" 
		      	update_criteria[1] << "#{column_name} != 0" 
	        else
	  	    	update_criteria[0] << "#{column_name} = NULL"
	    	   	update_criteria[1] << "#{column_name} is not NULL"
	  		end
	    end
	    update_criteria
	end

	def get_col_array(field, module_type, nested_date_drop_fields)
	  nested_date_drop_fields << ( field.global_field? ? "itil_#{module_type}_additional_data.#{field.column_name}" : "itil_#{module_type}_cust_fields.#{field.column_name}" ) if field.is_dropdown_or_date_or_nested_field?
	  col_array = [field.column_name]
	  if field.nested_field?
		  field.nested_fields.map do |nf|
				nested_date_drop_fields << ( field.global_field? ? "itil_#{module_type}_additional_data.#{nf.column_name}" : "itil_#{module_type}_cust_fields.#{nf.column_name}" )
			  col_array << nf.column_name
		  end
	  end
	  col_array
	end

	private

  def formserv_writes_enabled?
    config = Account.current.formserv_module_configuration_from_cache('Itil::ProblemField')
    config.try(:write_mode_formserv?) || false
  end

  def form_context(workspace)
    @form_context ||= workspace.global_workspace? ? Itil::GlobalProblemFormContext.new : Itil::WorkspaceProblemFormContext.new
  end

  def delete_formserv_field(workspace, field_id)
    tenant = workspace.global_workspace? ? Account.current : workspace
    begin
      form_service = FormService::FormAccess::FormAccessService.new(form_context(workspace))
      form_service.delete_field(tenant, field_id)
      enqueue_delete_reconciliation(workspace, field_id)
    rescue => e
      Rails.logger.error("Error updating Formserv form to delete ProblemField: account_id: #{Account.current.id}, workspace_id: #{workspace.display_id}, error: #{e.class} - #{e.message}, backtrace: #{e.backtrace && e.backtrace.join("\n")}")
    end
  end

  def enqueue_delete_reconciliation(workspace, field_id)
    form = form_context(workspace).get_form
    form_scope = workspace.global_workspace? ? "global" : "workspace"

    args = {
      current_account_id: Account.current.id,
      use_case: "field_delete",
      form_scope: form_scope,
      service_form_id: form.service_form_id,
      field_ids: [field_id]
    }
    args[:workspace_id] = workspace.display_id unless workspace.global_workspace?

    GlobalSidekiqWorker.enqueue(Problem::FormservWriteReconciliationWorker, args)
  rescue StandardError => e
    Rails.logger.error("[Formserv WriteReconciliation] Failed to enqueue field_delete reconciliation " \
                       "for account: #{Account.current.id} - #{e.message}")
  end
end
