class Ticket::UpdateTicketFieldValuesSidekiq < BaseWorker
	include ::Ticket::TicketField::Memcache

	JSON_TABLES = { text_field: [:text_blob, :paragraph_blob] }.freeze

	sidekiq_options queue: :update_custom_ticket_field, retry: 2

	def perform(args)
		account = Account.current
		workspace = Account.current.workspaces_from_cache_by_display_ids[args[:workspace_id].to_i]
		ws_scope = (workspace.present? && !workspace.global_workspace?) ? " (#{Helpdesk::Ticket.table_name}.workspace_id=#{workspace.display_id}) and " : ''
		field_names, ticket_filter_fields, conditions, additional_data_conditions, update_criteria, additional_data_criteria, central_push_arr = [], [], [], [], [], [], []
		non_serialized_para_fields = []
		json_data = json_data_hash
		preload_assoc = [:flexifield_def_entry, :workspace_field_mappings]
		custom_fields = account.all_ticket_fields.preload(preload_assoc).where(id: (args[:custom_field_ids] || args[:custom_field_id]))
		nested_fields = account.nested_ticket_fields.unscope(where: :deleted).where(id: args[:nested_child_ids], deleted: true)
		# TFS V2 - Delete the config when fields are deleted
		custom_dropdown_fields = custom_fields.where(field_type: 'custom_dropdown').map(&:tfs_field_name)
		custom_dropdown_fields << custom_fields.where(field_type: 'nested_field').map(&:tfs_field_name) # Nested Parent Fields
		custom_dropdown_fields << custom_fields.where(field_type: 'nested_field').map(&:nested_fields).flatten.map(&:tfs_field_name) # Nested Child Fields
		custom_fields.each do |field|
			ticket_central_custom_fields_hash(field, central_push_arr)
			if field.all_multi_select_field?
				condition = "#{ws_scope} JSON_EXTRACT(`multi_dropdown_data`, '$.#{field.prefered_ff_col}') IS NOT NULL AND #{Helpdesk::TicketMsValue.table_name}.account_id=#{account.id}"
				options_hash = { with_delay: true, exec_method_name: { nullify_and_sync_analytics_fields: [central_push_arr] }, exec_method_relation: :ticket, exec_method_class: Helpdesk::Ticket, select: %w[id ticket_id] }
				# TODO Need to update the same in in central and search
				Helpdesk::TicketMsValue.joins(:ticket).update_all_in_batches("multi_dropdown_data = JSON_REMOVE(multi_dropdown_data, '$.#{field.prefered_ff_col}') ", condition, options_hash)
			elsif field.lookup_field?
				col_array = [field.prefered_ff_col]
				criteria = get_default_value(col_array, field.dom_type)
				additional_data_criteria.concat(criteria[0])
				additional_data_conditions.concat(criteria[1])
				field_names << field.name
			elsif field.non_filterable_field?
				json_column = field.non_filterable_text_field? ? :text_blob : :paragraph_blob
				vir_col = field.prefered_ff_col
				Import::CustomField::NON_SERIALIZED_PARAGRAPH_FIELDS.include?(field.prefered_ff_col) ? (non_serialized_para_fields << vir_col) : (json_data[:text_field][json_column] << vir_col)
				if field.column_name.present?
					# can be removed once all old accounts are migrated and new field limit is enabled.
					col_array = [field.column_name]
					criteria = get_default_value(col_array, field.dom_type)
					update_criteria.concat(criteria[0])
					conditions.concat(criteria[1])
				end
			elsif field.field_type != "custom_content"
				col_array = []
				get_field_columns(field, col_array, ticket_filter_fields)
      			if field.is_dropdown_or_nested_field?
      				if field.nested_field?
      					field.nested_ticket_fields.includes(:flexifield_def_entry).each do |nf|
      						get_field_columns(nf, col_array, ticket_filter_fields)
      					end
      				end
      				field_names << field.name
      			end
				criteria = get_default_value(col_array, field.dom_type)
				if field.global_field? && TicketConstants::GLOBAL_FIELD_TYPES.include?(field.field_type)
					additional_data_criteria.concat(criteria[0])
					additional_data_conditions.concat(criteria[1])
				else
					update_criteria.concat(criteria[0])
					conditions.concat(criteria[1])
				end
			end
			field.destroy
		end

		nested_fields.each do |field|
			central_push_arr << custom_field_hash(field)
			col_array = []
			get_field_columns(field, col_array, ticket_filter_fields)
			criteria = get_default_value(col_array, field.dom_type)
			if field.global_field? && TicketConstants::GLOBAL_FIELD_TYPES.include?(field.field_type)
				additional_data_criteria.concat(criteria[0])
				additional_data_conditions.concat(criteria[1])
			else
				update_criteria.concat(criteria[0])
				conditions.concat(criteria[1])
			end
			field.destroy
		end

	    options_hash = { with_delay: true, exec_method_name: { nullify_and_sync_analytics_fields: [central_push_arr] },
				  		   exec_method_relation: 'flexifield_set',exec_method_class: Helpdesk::Ticket,
				  		   select: ['flexifields.id', 'flexifield_set_id'] }
		# after join update criteria for a checkbox, a dropdown and a dependant becomes:
		# ff_boolean01 = 0, ffs_01 = NULL, ffs_02=NULL, ffs_03 = NULL, ffs_04 = NULL
	    # and the select condition for a checkbox, a dropdown and a dependant becomes:
	    #ff_boolean01 != 0 OR ffs_01 is not NULL OR ffs_02 is not NULL OR ffs_03 is not NULL OR ffs_04 is not NULL 
		Flexifield.joins(:flexifield_set).update_all_in_batches(update_criteria.join(","), "#{ws_scope} (#{conditions.join(" OR ")})", options_hash) if update_criteria.present?
		if json_data.dig(:text_field, :text_blob).present? || json_data.dig(:text_field, :paragraph_blob).present?
			opts_hash = { with_delay: true, exec_method_name: { nullify_and_sync_analytics_fields: [central_push_arr] }, exec_method_relation: :ticket, exec_method_class: Helpdesk::Ticket, select: %w[id ticket_id] }
			criteria_hash = text_field_criteria_hash(json_data)
			para_field_criteria = get_default_value(non_serialized_para_fields, 'paragraph')
			criteria_hash[:update_criteria].concat(para_field_criteria[0])
			criteria_hash[:conditions].concat(para_field_criteria[1])
			Helpdesk::TicketTextFieldData.joins(:ticket).update_all_in_batches(criteria_hash[:update_criteria].join(', '), "#{ws_scope} (#{criteria_hash[:conditions].join(' OR ')})", opts_hash)
		end
		if additional_data_criteria.present?
			options_hash = { with_delay: true, exec_method_name: { nullify_and_sync_analytics_fields: [central_push_arr] }, exec_method_relation: :ticket, exec_method_class: Helpdesk::Ticket, select: %w[id ticket_id] }
			Helpdesk::TicketAdditionalData.joins(:ticket).update_all_in_batches(additional_data_criteria.join(","), "#{ws_scope} (#{additional_data_conditions.join(" OR ")})", options_hash)
		end
		clear_cache
		Helpdesk::TicketField.delete_from_filter(ticket_filter_fields) if ticket_filter_fields.present?
		Helpdesk::TicketField.deactivate_widgets(field_names) if (field_names.present? and account.custom_dashboard_enabled?)
		handle_tfs_custom_field_configs(custom_dropdown_fields) if Account.current.mee_tfs_custom_fields?
	end

	private

	def get_field_columns(field, col_array, ticket_filter_fields)
		col_name = field.global_field? ? field.prefered_ff_col : field.flexifield_def_entry&.flexifield_name
		return if col_name.nil?
		col_array << col_name
		ticket_filter_fields << (field.global_field? ? "helpdesk_ticket_additional_data.#{col_name}" : "flexifields.#{col_name}" ) if field.field_type.eql?('nested_child') || field.is_dropdown_or_nested_field? || %w(custom_checkbox custom_date).include?(field.field_type)
	end

	def ticket_central_custom_fields_hash(field, fields_arr)
		fields_arr << custom_field_hash(field)
		return unless field.nested_field?
			field.nested_ticket_fields.map do |nf|
				fields_arr << custom_field_hash(nf)
			end
	end

	def custom_field_hash(field)
		{ name: field.name[0..(field.name.rindex('_') - 1)], column: field.try(:field_column_name) || field.column_name, value: nil, type: (field.flexifield_def_entry&.flexifield_coltype || field.field_type)&.sub('custom_', ''), label: field.label.presence || '' }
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

	def json_data_hash
		JSON_TABLES.each_with_object({}) do |(field_type, json_columns), field_hash|
			field_hash[field_type] = {}
			json_columns.each { |col| field_hash[field_type][col] = [] }
		end
	end

	def json_column_criteria(json_column, prefered_ff_cols)
		# [[update_criteria], [condition]]
		# update_criteria - ["text_blob = JSON_REMOVE(`text_blob`, '$.ctf_123','$.ctf_456')"]
		# condition - ["JSON_EXTRACT(`text_blob`, '$.ctf_123','$.ctf_456') IS NOT NULL"]
		[["#{json_column} = JSON_REMOVE(`#{json_column}`, '$.#{prefered_ff_cols.join("','$.")}')"], ["JSON_EXTRACT(`#{json_column}`, '$.#{prefered_ff_cols.join("','$.")}') IS NOT NULL"]]
	end

	def text_field_criteria_hash(json_data)
		text_blob_data, paragraph_blob_data = json_data.dig(:text_field, :text_blob), json_data.dig(:text_field, :paragraph_blob)
		json_col_criteria = []
		json_col_criteria.concat(json_column_criteria(:text_blob, text_blob_data)) if text_blob_data.present?
		json_col_criteria.concat(json_column_criteria(:paragraph_blob, paragraph_blob_data)) if paragraph_blob_data.present?
		criteria_hash = { conditions: [], update_criteria: [] }
		json_col_criteria.each_slice(2) do |criteria|
			criteria_hash[:update_criteria].push(criteria.first)
			criteria_hash[:conditions].push(criteria.last)
		end
		criteria_hash
	end

	def handle_tfs_custom_field_configs(custom_dropdown_fields)
		custom_dropdown_fields = custom_dropdown_fields.flatten

		tfs_config = Config.ml_tfs
		tfs_config.config[:trained_data]&.delete_if { |field| custom_dropdown_fields.include?(field["name"]) }
		tfs_config.config[:fields]&.delete_if { |field| custom_dropdown_fields.include?(field) }
		tfs_config.save
	end
end