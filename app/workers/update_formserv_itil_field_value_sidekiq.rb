# frozen_string_literal: true

class UpdateFormservItilFieldValueSidekiq < BaseWorker
  # include Cache::Memcache::Itil::CustomField

  sidekiq_options queue: :itil_field_update

  # MODELS = {
  #   problem: Itil::ProblemCustField,
  #   change: Itil::ChangeCustField,
  #   release: Itil::ReleaseCustField
  # }

  # rubocop:disable Cop/CopDisableFinder, Metrics/AbcSize
  def perform(args)
    account = Account.current
    # field_names, nested_date_drop_fields, update_criteria, additional_data_criteria, conditions, additional_data_conditions, central_push_arr = [], [], [], [], [], [], []
    module_type = args[:mod].gsub('_field', '')
    # field_table = MODELS[module_type.to_sym]
    # preload_assoc = [:nested_fields, :workspace_field_mappings]

    workspace = Account.current.workspaces_from_cache_by_display_ids[args[:workspace_id].to_i]
    field_ids = Array(args[:custom_field_ids] || args[:custom_field_id])
    field_ids.map!(&:to_i)

    custom_fields = if workspace.global_workspace?
      account.send("global_#{module_type}_form").flat_fields.select { |field| field_ids.include?(field.id.to_i) }
    else
      workspace.send("workspace_#{module_type}_form").flat_fields.select { |field| field_ids.include?(field.id.to_i) }
    end

    # ws_scope = (workspace.present? && !workspace.global_workspace?) ? " (itil_#{module_type.pluralize}.workspace_id=#{workspace.display_id}) and " : ''

    custom_fields.each do |field|
      # itil_central_custom_fields_hash(field, central_push_arr)

      # if field.global_field?
      #   criteria = get_default_value(get_col_array(field, module_type, nested_date_drop_fields), field.dom_type)
      #   additional_data_criteria.concat(criteria[0])
      #   additional_data_conditions.concat(criteria[1])
      #   field_names << field.name if field.dropdown_or_nested_field?
      # else
      #   criteria = get_default_value(get_col_array(field, module_type, nested_date_drop_fields), field.dom_type)
      #   update_criteria.concat(criteria[0])
      #   conditions.concat(criteria[1])
      #   field_names << field.name if field.dropdown_or_nested_field?
      # end
      delete_formserv_field(workspace, field.id)
    end

    # after join update criteria for a checkbox, a dropdown and a dependant in problems becomes ,
    # boolean_pr_01 = 0, string_pr_01 = NULL, string_pr_02=NULL, string_pr_03 = NULL, string_pr_04 = NULL
    # and the select condition for a checkbox, a dropdown and a dependant in problems becomes ,
    # boolean_pr_01 != 0 OR string_pr_01 is not NULL  OR ffs_02 is not NULL OR string_pr_03 is not NULL OR string_pr_04 is not NULL

    # options_hash = { exec_method_name: {nullify_and_sync_analytics_fields: [central_push_arr]},
    #                  exec_method_relation: module_type,exec_method_class: Object.const_get("Itil::#{module_type.titleize}"),
    #                  select: ["#{field_table.table_name}.id","#{module_type}_id"] }
    # field_table.joins(module_type.to_sym).update_all_in_batches(update_criteria.join(","), "#{ws_scope} (#{conditions.join(' OR ')})", options_hash) if update_criteria.present?
    # if additional_data_criteria.present?
    #   options_hash = { exec_method_name: {nullify_and_sync_analytics_fields: [central_push_arr]}, exec_method_relation: module_type, exec_method_class: Object.const_get("Itil::#{module_type.titleize}"), select: ["id" , "#{module_type}_id"]}
    #   Itil.const_get("#{module_type.capitalize}AdditionalData").joins(module_type.to_sym).update_all_in_batches(additional_data_criteria.join(","), "#{ws_scope} (#{additional_data_conditions.join(" OR ")})", options_hash)
    # end
    # send(:"clear_#{module_type}_fields_cache")
    # Itil::CustomFormField.delete_from_custom_filter(Account.current.send("#{module_type}_filters"),
    #                                                 nested_date_drop_fields) if nested_date_drop_fields.present?
    # Itil::CustomFormField.deactivate_widgets(field_names,
    #                                          module_type.to_sym) if field_names.present? && account.custom_dashboard_enabled?
  end
  # rubocop:enable Cop/CopDisableFinder, Metrics/AbcSize

  # def itil_central_custom_fields_hash(field, fields_arr)
  #   fields_arr << custom_field_hash(field)
  # end

  # def custom_field_hash(field)
  #   { name: field.name[0..(field.name.rindex('_') - 1)], column: field.column_name, value: nil, type: field.field_type&.sub('custom_', ''), label: field.label.presence || '' }
  # end

  # def get_default_value(col_array, dom_type)
  #   update_criteria = [[],[]]
  #   col_array.each do |column_name|
  #     if dom_type.eql?('checkbox'.freeze)
  #       update_criteria[0] << "#{column_name} = 0"
  #       update_criteria[1] << "#{column_name} != 0"
  #     else
  #       update_criteria[0] << "#{column_name} = NULL"
  #       update_criteria[1] << "#{column_name} is not NULL"
  #     end
  #   end
  #   update_criteria
  # end

  # def get_col_array(field, module_type, nested_date_drop_fields)
  #   nested_date_drop_fields << (field.global_field? ? "itil_#{module_type}_additional_data.#{field.column_name}" : "itil_#{module_type}_cust_fields.#{field.column_name}") if field.dropdown_or_nested_field? || field.custom_date_field?
  #   col_array = [field.column_name]
  #   col_array
  # end

  private

  def form_context(workspace)
    @form_context ||= workspace.global_workspace? ? Itil::GlobalProblemFormContext.new : Itil::WorkspaceProblemFormContext.new
  end

  def delete_formserv_field(workspace, field_id)
    tenant = workspace.global_workspace? ? Account.current : workspace
    begin
      FormService::FormAccess::FormAccessService.new(form_context(workspace)).delete_field(tenant, field_id)
    rescue => e
      Rails.logger.error("Error updating Formserv form to delete ProblemField: account_id: #{Account.current.id}, workspace_id: #{workspace.display_id}, error: #{e.class} - #{e.message}, backtrace: #{e.backtrace && e.backtrace.join("\n")}")
    end
  end
end
