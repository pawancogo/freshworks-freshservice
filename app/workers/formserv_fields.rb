# frozen_string_literal: true
class FormservFields
  module NullifyFormservFieldValueCommonMethod
    private

    def mod_type_task?(mod)
      return false if mod.blank?
      mod = mod.to_sym
      [:ticket_task, :problem_task, :change_task, :release_task].include?(mod)
    end

    def scoper(account, klass, mod)
      return klass.where(account_id: account.id) unless mod_type_task?(mod)
      klass.where(account_id: account.id, it_task_form_id: account.send("#{mod}_form").id)
    end

    def handle_task_custom_filters(mod, column_name)
      parent_module_id = FormService::Constants::FORM_MODULES[mod]
      Account.current.task_custom_filters.each do |task_filter|
        cond_arr = task_filter.data[:data_hash]
        next if cond_arr.detect { |x| x['condition'].eql?('taskable_type') && x['value'].eql?(parent_module_id.to_s) }.blank?
        cond_arr.delete_if { |con| con['condition'].eql?("itil_task_field_data.#{column_name}") }
        task_filter.query_hash = cond_arr
        task_filter.save
      end
    end
  end

  class NullifyFormservFieldValue < BaseWorker
    # use this class for all future Formserv delete operations
    sidekiq_options queue: :random_jobs, failures: :exhausted
    include FormservFields::NullifyFormservFieldValueCommonMethod

    def perform(args)
      account = Account.current
      return if account.nil?
      args.symbolize_keys!
      klass = args[:klass].constantize if args[:klass]
      pre_delete_operations(klass, account)
      if args[:mod]
        form = account.send("#{args[:mod]}_form")
        delete_multi_table_data(account, klass, args)
        form.delete_field(args[:field_id])
        form.send(:clear_form_cache) if form.is_a?(Itil::ItTaskForm)
      else
        default_value = get_default_value(args[:column_name])
        klass.where(account_id: account.id).update_all_in_batches("#{args[:column_name]}=#{default_value}")
      end
      post_delete_operations(klass, account)
    end

    def pre_delete_operations(klass, account)
      # Pre delete hooks
    end

    def post_delete_operations(klass, account)
      # post delete hooks
    end

    def delete_multi_table_data(account, klass, args)
      klass_text_field = args[:klass_text_field].constantize if args[:klass_text_field]
      mod = args[:mod].to_sym
      klass_parent_info = FormService::Constants::KLASS_TABLE_PARENT_INFO
      column_type = klass_parent_info[mod]&.dig(:type)
      if mod_type_task?(mod) && args[:column_name].starts_with?('gf_formula')
        nullify_task_formula_field(account, mod, args[:column_name])
        handle_task_custom_filters(mod, args[:column_name])
        return
      elsif args[:column_name].starts_with?('cf_blob') || (mod_type_task?(mod) && args[:column_name].starts_with?('gf_blob'))
        if klass_parent_info.key?(mod) && column_type.eql?('json') # handled for json column_type
          field_table = klass_text_field.table_name
          column_value_removal_sql_query = "#{field_table}.blob = JSON_REMOVE(#{field_table}.blob, '$.#{args[:column_name]}')"

          scoper(account, klass_text_field, mod).update_all_in_batches(
                    column_value_removal_sql_query,
                    "JSON_EXTRACT(`blob`,'$.#{args[:column_name]}') IS NOT NULL",
                    { exec_method_name: { push_to_central_v2: nil }, exec_method_relation: "#{klass_parent_info[mod][:parent_name]}",
                      exec_method_class: klass_parent_info[mod][:parent_class].constantize, select: [ "#{klass_text_field.table_name}.id", "#{klass_parent_info[mod][:parent_id]}" ]})
        else  # handled for mediumblob column_type
          klass_text_field.where(account_id: account.id).find_in_batches(batch_size: 500) do |fields|
            obj_ids = []
            fields.each do |field|
              next if (field[:blob] && field[:blob][args[:column_name]]).blank?
              field[:blob].delete(args[:column_name])
              field.update(blob: field[:blob])
              obj_ids << field.send(klass_parent_info[mod][:parent_id]) if klass_parent_info[mod]
            end
            next unless klass_parent_info[mod] # handling for application form field destroy to trigger cmdb_application_update central push
            account.send(klass_parent_info[mod][:mod_association]).where(id: obj_ids).find_each do |obj|
              obj.push_to_central_v2
            end
          end
        end
      else
        default_value = get_default_value(args[:column_name])
        options = { exec_method_name: { push_to_central_v2: nil }, exec_method_relation: "#{klass_parent_info[mod][:parent_name]}",
                    exec_method_class: klass_parent_info[mod][:parent_class].constantize, select: [ "#{klass.table_name}.id", "#{klass_parent_info[mod][:parent_id]}" ]} if klass_parent_info.key?(mod)
        scoper(account, klass, mod).update_all_in_batches( "#{args[:column_name]}=#{default_value}", "#{args[:column_name]} IS NOT NULL", options || {})
      end
      handle_task_custom_filters(mod, args[:column_name]) if mod_type_task?(mod) && !args[:column_name].starts_with?('gf_blob')
    end

    # Removes a formula field's computed value from the formulas JSON column in
    # itil_task_additional_data for all tasks of the given module.
    def nullify_task_formula_field(account, mod, column_name)
      module_id = FormService::Constants::FORM_MODULES[mod]
      taskable_type = FormService::Constants::IT_TASK_MODULE_WITH_TASKABLE_TYPE_HASH[module_id]

      account.itil_tasks.by_module(taskable_type).in_batches do |tasks|
        Itil::ItTaskAdditionalData
          .where(account_id: account.id, task_id: tasks.select(:id))
          .where("JSON_EXTRACT(formulas, '$.#{column_name}') IS NOT NULL")
          .update_all_in_batches(
            "formulas = JSON_REMOVE(formulas, '$.#{column_name}')",
            nil,
            {
              exec_method_name: { push_to_central_v2: nil },
              exec_method_relation: :task,
              exec_method_class: Itil::ItTask,
              select: %w[id task_id]
            }
          )
      end
    end

    def get_default_value(column_name)
      (column_name.starts_with?('cf_boolean') || column_name.starts_with?('gf_boolean')) ? 0 : 'null'
    end

  end

  class NullifyFormservChoiceValue < BaseWorker
    # use this class for all future Formserv delete operations
    sidekiq_options queue: :random_jobs, failures: :exhausted
    include FormservFields::NullifyFormservFieldValueCommonMethod

    def perform(args)
      account = Account.current
      return if account.nil?
      args.symbolize_keys!
      klass = args[:klass].constantize if args[:klass]
      clear_data_table_info(account, klass, args)
      post_delete_operations(klass, account)
    end

    def post_delete_operations(klass, account)
      # post delete hooks
    end

    def clear_data_table_info(account, klass, args)
      mod = args[:mod].to_sym
      klass_parent_info = FormService::Constants::KLASS_TABLE_PARENT_INFO
      options = { exec_method_name: { push_to_central_v2: nil }, exec_method_relation: "#{klass_parent_info[mod][:parent_name]}",
                  exec_method_class: klass_parent_info[mod][:parent_class].constantize, select: [ "#{klass.table_name}.id", "#{klass_parent_info[mod][:parent_id]}" ]}
      scoper(account, klass, mod).update_all_in_batches("#{args[:column_name]}=null", "#{args[:column_name]} = #{args[:choice_id]}", options)
      handle_task_custom_filters(mod, args[:column_name]) if mod_type_task?(mod)
    end
  end
end
