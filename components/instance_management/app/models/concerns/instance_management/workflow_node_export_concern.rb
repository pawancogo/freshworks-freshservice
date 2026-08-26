# frozen_string_literal: true
# rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Metrics/MethodLength, Metrics/AbcSize, Cop/CopDisableFinder
module InstanceManagement
  module WorkflowNodeExportConcern
    extend ActiveSupport::Concern
    include Workflow::NodeLimitHelper
    include WorkflowNodes::Action::SendApprovalMail::SandboxUtil
    include ::Itil::BusinessObject::Helpers

    SUPPORTED_CUSTOM_FIELDS = %w(custom_text custom_paragraph custom_checkbox custom_number custom_multi_select_dropdown custom_dropdown custom_date custom_decimal custom_lookup custom_multi_lookup nested_field custom_phone_number custom_url)
    MODULE_FIELD_TYPES = %w(ticket_fields problem_fields change_fields release_fields).freeze
    CONFIG_ITEMS = 'config_items'
    SR_LOOKUP_FIELDS = 'sr_lookup_fields'

    def transform_node(node_hash)
      return node_hash if node_hash[:data].blank?
      node_type = node_type(node_hash[:wf_node]).to_sym
      if node_type.eql?(:condition)
        transform_condition_node(node_hash)
      elsif node_type.eql?(:webrequest)
        transform_credential_id(node_hash)
      elsif node_type.eql?(:timer)
        transform_business_hours_id(node_hash)
      elsif node_type.eql?(:reader)
        transform_reader_node(node_hash)
      elsif node_type.eql?(:subflow)
        transform_subflow_node(node_hash)
      elsif node_type.eql?(:loop_block)
        transform_loop_block_node(node_hash)
      else
        transform_action_node(node_hash)
      end
    end

    def transform_action_node(node_hash)
      node_data = node_hash.dig(:data, :actions)
      return node_hash if node_data.blank?

      self.evaluate_on = node_hash.dig(:data, :target)
      transform_node_data(node_data)
      node_hash
    end

    def transform_condition_node(node_hash)
      node_data = node_hash.dig(:data, :any) || node_hash.dig(:data, :all)
      return node_hash if node_data.blank?

      transform_node_data(node_data, :condition)
      node_hash
    end

    def transform_node_data(node_data, node_type = :action, nested_field = false)
      t = %w(set_requester set_request_for)
      orginal_evaluate_on = evaluate_on
      node_data.map! do |n_data|
        if node_type == :action
          action_name = n_data[:name]
          if action_name == 'add_a_cc'
            next transform_add_a_cc(n_data)
          elsif t.include?(action_name)
            next transform_set_requester(n_data)
          end
        end
        if loop_reader_condition?(n_data)
          business_object = Account.current.business_objects.find_by(api_name: node_context_data[n_data[:evaluate_on].to_i][:loop_evaluate_on_co_id])
          construct_dependency(business_object, business_object.id, :BusinessObjectConfiguration)
        elsif loop_block_condition?(n_data)
          original_name = n_data[:name]
          current_node_context = node_context_data[n_data[:evaluate_on].to_i]
          n_data[:name] = current_node_context['value'] if current_node_context.present? && (module_field_type?(current_node_context['name']) || node_context_data[n_data[:evaluate_on].to_i]['name'].eql?(SR_LOOKUP_FIELDS))
          n_data[:name] = 'associated_asset_ids' if current_node_context.present? && current_node_context['value'].to_s.eql?(CONFIG_ITEMS)
          transform_loop_filter_evaluate_on(n_data, node_type) if %w(loop_block).include?(n_data[:parent_type])
          transform_sr_field_refs(n_data) if node_context_data[n_data[:evaluate_on].to_i]['name'].eql?(SR_LOOKUP_FIELDS)
          self.evaluate_on_loop_context = evaluate_on
          fetch_by = :name if current_node_context.present? && (module_field_type?(current_node_context['name']) || current_node_context['value'].to_s.eql?(CONFIG_ITEMS))
        end
        field_name = extract_field_name(n_data)
        self.evaluate_on = n_data[:evaluate_on] if node_type.eql?(:condition) && !nested_field && !loop_block_condition?(n_data)
        transform_nested_fields(n_data, node_type) if n_data[:field_type].in?(%w[default_category nested_field]) && !(%w(input output subflow).include?(n_data[:parent_type]) && node_type.eql?(:action))
        self.entity_field = (n_data[:field_type].present? && SUPPORTED_CUSTOM_FIELDS.include?(n_data[:field_type])) || n_data[:date_field] || nested_field || (n_data[:field_type].eql?('default_category') && node_type.eql?(:condition)) || customizable_default_field(n_data[:name])
        self.evaluate_on = n_data[:evaluate_on] if node_type.eql?(:condition) && !nested_field && !loop_block_condition?(n_data) # evaluate_on will be overridden in transform_nested_fields recursive call
        transform_name_attr(n_data, node_type, field_name, entity_field: entity_field, evaluate_on: evaluate_on, fetch_by: fetch_by)
        n_data = transform_node_value(n_data, node_type)
        transform_lookup_data(n_data)
        method_name = "transform_#{n_data[:name]}"
        send(method_name, n_data) if !entity_field && respond_to?(method_name)
        transform_sr_fields(n_data)
        self.entity_field = nil
        n_data[:name] = original_name if current_node_context.present? && (module_field_type?(current_node_context['name']) || current_node_context['value'].to_s.eql?(CONFIG_ITEMS) || node_context_data[n_data[:evaluate_on].to_i]['name'].eql?(SR_LOOKUP_FIELDS))
        n_data
      end
      self.evaluate_on = orginal_evaluate_on
    end

    def loop_reader_condition?(n_data)
      n_data[:parent_type] == 'loop_block' && node_context_data.present? && node_context_data[n_data[:evaluate_on].to_i].present? && node_context_data[n_data[:evaluate_on].to_i][:loop_evaluate_on_co_type].present?
    end

    def loop_block_condition?(n_data)
      n_data[:parent_type] == 'loop_block' && node_context_data.present? && node_context_data[n_data[:evaluate_on].to_i].present? && (module_field_type?(node_context_data[n_data[:evaluate_on].to_i]['name']) || %w(ticket problem change release).include?(node_context_data[n_data[:evaluate_on].to_i]['name']) || node_context_data[n_data[:evaluate_on].to_i]['name'].eql?(SR_LOOKUP_FIELDS))
    end

    def module_field_type?(field_name)
      MODULE_FIELD_TYPES.include?(field_name)
    end

    # node_data in Condition Node                       |   node_data in Action Node
    # {:evaluate_on=>"change",                          |   {:name=>"change_type",
    #  :name=>"change_type",                            |    :value=>"2"}
    #  :parent_value=>"",                               |
    #  :multilevel_key=>"Change Fields",                |
    #  :multilevel_label=>"Change Fields.Change Type",  |
    #  :operator=>"is",                                 |
    #  :value=>"2"}                                     |

    def transform_name_attr(node_data, node_type, name_attr, **options)
      if reader_lhs_field(node_data, node_type) || !options[:entity_field]
        transform_field_name(name_attr) if name_attr == 'change_type' && %w(associated_changes change parent_change).include?(options[:evaluate_on])
        node_data[:name] = name_attr
      else
        fetch_by = options[:fetch_by] if options[:fetch_by].present?
        node_data[:name] = transform_field_name(name_attr, node_data[:field_type], fetch_by)
      end
    end

    def transform_node_value(n_data, node_type)
      return n_data if untransformable_node_data?(n_data, node_type)
      orginal_evaluate_on = evaluate_on
      if %w(input output subflow).include?(n_data[:parent_type]) && node_type.eql?(:condition)
        n_data = transform_sf_filter(n_data, node_type)
      elsif %w(input output subflow).include?(n_data[:parent_type]) && node_type.eql?(:action)
        n_data = transform_sf_action(n_data, node_type)
      elsif n_data[:parent_type].eql?('reader')
        reader_node_id = node_type.eql?(:condition) ? n_data[:evaluate_on] : n_data[:parent_value]
        business_object = node_context_data.dig(reader_node_id.to_i, :bo)
        n_data = transform_bo_filter(business_object, n_data, node_type)
      elsif loop_reader_condition?(n_data)
        business_object = Account.current.business_objects.find_by(api_name: node_context_data[n_data[:evaluate_on].to_i][:loop_evaluate_on_co_id])
        n_data = transform_bo_filter(business_object, n_data, node_type)
      # RHS action
      elsif n_data[:name].eql?('hardware::product') || (n_data[:multilevel_label].present? && n_data[:multilevel_label].eql?('Asset Fields.Product'))
        n_data[:value] = transform_value_for_asset(n_data[:value], :product)
      # RHS condition
      elsif n_data[:name].eql?('hardware::vendor') || (n_data[:multilevel_label].present? && n_data[:multilevel_label].eql?('Asset Fields.Vendor'))
        n_data[:value] = transform_value_for_asset(n_data[:value], :vendor)
      # RHS condition
      elsif n_data[:multilevel_label].present? && node_type.eql?(:action)
        self.evaluate_on = n_data[:parent_value] if n_data[:parent_value].in?(Va::WfAutomationDefinition::PERMITTED_EVALUATE_ON)
        n_data[:value] = transform_field_name(n_data[:value], n_data[:field_type])
      # RHS condition
      elsif n_data[:rhs_multilevel_label].present? && node_type.eql?(:condition)
        self.evaluate_on = n_data[:rhs_parent_value] if n_data[:rhs_parent_value].in?(Va::WfAutomationDefinition::PERMITTED_EVALUATE_ON)
        n_data[:value] = transform_field_name(n_data[:value], n_data[:field_type])
      elsif n_data[:value].present?
        n_data[:value] = transform_value(n_data[:value], n_data[:name].to_sym)
      end
      self.evaluate_on = orginal_evaluate_on
      n_data
    end

    def reader_lhs_field(n_data, node_type)
      node_type.eql?(:condition) && ('reader'.eql?(n_data[:parent_type]) || loop_reader_condition?(n_data))
    end

    def untransformable_node_data?(n_data, node_type)
      n_data[:name].to_sym.eql?(:send_approval_mail) ||
      (node_type.eql?(:condition) && %w(reader input output subflow).include?(n_data[:rhs_parent_type]))
    end

    def transform_nested_fields(n_data, node_type)
      n_data[:category_name] = transform_field_name(n_data[:category_name], n_data[:field_type]) if n_data[:category_name].present?
      transform_node_data(n_data[:nested_rules], node_type, n_data[:field_type].eql?('nested_field'))
    end

    def transform_lookup_data(n_data)
      return n_data if n_data[:lookup_data].blank?
      n_data[:lookup_data] = transform_field_name(n_data[:lookup_data])
      n_data
    end

    def transform_add_task(n_data)
      n_data[:assign_to] = transform_value(n_data[:assign_to], :user_id)
      n_data[:workspace_id] = transform_value(n_data[:workspace_id], :workspace_id) if n_data.key?(:workspace_id)
      n_data[:group_belongs] = transform_value(n_data[:group_belongs], :group_id)
      n_data[:custom_field] = transform_task_custom_fields(n_data[:custom_field]) if n_data.key?(:custom_field)
    end

    def transform_set_requester(action)
      ut = InstanceManagement::Utils
      case
      when action[:readers].present?
        pv = action.dig(:readers, 0, 'node_id')
        bo = node_context_data.dig(pv.to_i, :bo)
        if bo
          f = bo.lego_fields.detect { |f| f.name == action[:value] }
          f && construct_dependency(f, action[:value], :LegoFieldConfiguration)
        end

      when action[:lookup_data].present?
        fn = action[:lookup_data].shift

        f = module_fields_list.detect { |f| f.name == fn }
        f && (v = construct_dependency(f, fn, field_module_type))
        f || (v = ut.apply_not_transformed_mark(fn))

        action[:lookup_data].unshift(v)

      when action[:sr_lookup_fields].present?
        item_id = action[:sr_lookup_fields].keys.first

        iv, fv = nil, nil
        i = cat_item_by_id(item_id)
        if i
          ian = construct_dependency(i, item_id, :CatalogItemConfiguration)
          iv = ut.key_by_item_and_ws_api_names(ian, i.workspace.api_name)

          f = i.flat_fields.detect { |f| f.name == action[:value] }
          f && (fv = construct_dependency(f, action[:value], :CatalogItemFormFieldConfiguration))
          f || (fv = ut.apply_not_transformed_mark(action[:value]))
        else
          iv = ut.apply_not_transformed_mark(item_id)
          fv = ut.apply_not_transformed_mark(action[:value])
        end

        action[:value] = fv
        item_data = action[:sr_lookup_fields].delete(item_id)
        item_data.try(:dig, 0).try(:key?, 'value') && (item_data[0]['value'] = fv)
        action[:sr_lookup_fields][iv] = item_data

      when action[:value].to_s.to_i > 0
        action[:direct_user] = true
        su = Account.current.system_user_from_cache
        u = (action[:value].to_s == su.try(:id).to_s) ? su : Account.current.users.find_by(id: action[:value])
        u && (action[:value] = construct_dependency(u, action[:value], :UserConfiguration))
        u || (action[:value] = ut.apply_not_transformed_mark(action[:value]))
      end

      action
    end

    def transform_add_a_cc(n_data)
      n_data = transform_lookup_data(n_data) if n_data[:lookup_data].present?
      n_data = transform_sr_fields_email(n_data, :sr_lookup_fields) if n_data[:sr_lookup_fields].present?
      n_data[:value] = transform_value(n_data[:value], n_data[:name].to_sym) if n_data[:value].present?
      n_data[:rg_list] = transform_value(n_data[:rg_list], :requester_group_id) if n_data[:rg_list].present?
      n_data[:ag_list] = transform_value(n_data[:ag_list], :group_id) if n_data[:ag_list].present?
      n_data
    end

    def transform_add_note(n_data)
      identity_key = "value_#{n_data[:identity]}".to_sym
      return if n_data[identity_key].blank?
      emails = Array(n_data[identity_key])
      emails.each do |email|
        reversed_email = email.reverse
        derived_email = reversed_email.slice(1, (reversed_email.index('<') || reversed_email.size) - 1).reverse
        user = Account.current.users.find_by(email: derived_email)
        construct_dependency(user, derived_email, :UserConfiguration)
      end
    end

    def transform_send_email_to_requester(n_data)
      n_data[:email_from] = transform_value(n_data[:email_from], :user_id) if n_data.key?(:email_from)
    end

    def transform_send_approval_mail(n_data)
      if n_data.key?(:meta)
        n_data = transform_send_approval_mail_v2(n_data)
      else
        if n_data[:value].is_a?(Hash)
          n_data[:value]['user_data'] = transform_value(n_data.dig(:value, 'user_data'), :user_id) if n_data.dig(:value, 'user_data').present?
          n_data[:value]['cab_agents'] = transform_value(n_data.dig(:value, 'cab_agents'), :user_id) if n_data.dig(:value, 'cab_agents').present?
          n_data[:value]['cab_data'] = transform_value(n_data.dig(:value, 'cab_data'), :cab_group_id) if n_data.dig(:value, 'cab_data').present?
          n_data[:value] = transform_change_approval_mail(n_data[:value]) if evaluate_on.eql?('change') && n_data[:value].keys.first.to_i.to_s == n_data[:value].keys.first
        else
          n_data[:value] = transform_value(n_data[:value], n_data[:name].to_sym)
        end
      end
      n_data
    end

    def transform_change_approval_mail(n_data_value)
      n_data_value_transformed = {}
      n_data_value.each do |group_id, group_members|
        n_data_value_transformed[transform_value(group_id, :group_id)] = transform_value(group_members, :user_id)
      end
      n_data_value_transformed[:cab_old_format] = true
      n_data_value_transformed
    end

    def transform_send_email_to(n_data)
      n_data[:email_from] = transform_value(n_data[:email_from], :user_id) if n_data.key?(:email_from)
      Workflow::BaseSendEmailTransformer.email_options.each do |type|
        next if n_data[type].blank?
        if n_data[type].is_a?(String)
          user_data = n_data.delete(type)
          n_data[type] ||= {}
          n_data[type]['user'] = transform_value(user_data.split(','), :user_id)
        else
          n_data[type]['user'] = transform_value(n_data[type]['user'], :user_id)
        end
        n_data[type]['rg_list'] = transform_value(n_data[type]['rg_list'], :requester_group_id) || []
        n_data[type]['ag_list'] = transform_value(n_data[type]['ag_list'], :group_id) || []
        n_data[type]['cab'] = transform_value(n_data[type]['cab'], :cab_group_id) if n_data[:email_to].key?('cab')
        n_data[type]['lookup_data'] = transform_field_name(n_data[type]['lookup_data']) || []
        transform_sr_fields_email(n_data[type], 'sr_lookup_fields') if n_data[type]['sr_lookup_fields'].present?
      end
    end

    def transform_send_email_to_agent(n_data)
      n_data[:email_from] = transform_value(n_data[:email_from], :user_id) if n_data.key?(:email_from)
      n_data[:email_to] = transform_value(n_data[:email_to], :user_id) if n_data[:email_to].present?
    end
    alias :send_email_to_requester :transform_send_email_to_agent

    def transform_send_email_to_group(n_data)
      n_data[:email_from] = transform_value(n_data[:email_from], :user_id) if n_data.key?(:email_from)
      n_data[:email_to] = transform_value(n_data[:email_to], :group_id)
    end

    def transform_subflow_node(node_hash)
      subflow_hash = node_hash[:subflow].to_h
      subflow = Account.current.workflows.find_by(id: subflow_hash[:id])
      return node_hash if subflow.blank?
      node_hash[:subflow][:api_name] = construct_dependency(subflow, subflow_hash[:id], subflow_hash[:configuration_name].to_sym)
      populate_subflow_output_lookup(node_hash, subflow)
      transform_mapping_data(node_hash)
      node_hash
    end

    def populate_subflow_output_lookup(node_hash, subflow)
      return if node_hash.blank? || subflow.blank?
      wf_node = node_hash[:wf_node]
      return if wf_node.blank?
      subflow_def = subflow.subflow_defs&.find_by(wf_node: Workflow::SubflowDef::TYPES[:subflow])
      return if subflow_def.blank?
      output_lookup = {}
      output_data = subflow_def[:output_data]
      if output_data.present? && output_data.is_a?(Array)
        output_data.each do |output|
          next if output.blank?
          output_key = output.dig(:key)
          next if output_key.blank?
          fs_object = output.dig(:fs_object)
          output_lookup[output_key] = fs_object
        end
      end
      node_context_data[wf_node.to_i] = output_lookup
    end

    def transform_mapping_data(node_hash)
      mapping_data = node_hash.dig(:data, :mappings)
      return node_hash if mapping_data.blank?
      mapping_data.each do |mapping|
        transform_object_reference(mapping.dig(:fs_object), mapping.dig(:type))
        mapping[:value] = transform_evaluate_on(mapping.dig(:value), mapping)
      end
    end

    def transform_reader_node(node_hash)
      bo_id = node_hash.dig(:data, :evaluate_on)
      evaluate_type = node_hash.dig(:data, :evaluate_type)
      if evaluate_type.eql?('custom_objects')
        business_object = Account.current.business_objects.find_by(id: bo_id)
        return node_hash if business_object.blank?
        node_context_data[node_hash[:wf_node].to_i] = { bo_id: bo_id, bo: business_object }
        node_hash[:data][:bo_api_name] = construct_dependency(business_object, bo_id, :BusinessObjectConfiguration)
        filters = node_hash.dig(:data, :any) || node_hash.dig(:data, :all)
        filters.map! do |filter|
          orginal_evaluate_on = evaluate_on
          self.evaluate_on = 'requester' if filter[:parent_value].eql?('requested_for_fields') || filter[:parent_value].eql?('requester_fields')
          self.evaluate_on = filter[:parent_value].split('_')[0] if module_field_type?(filter[:parent_value])
          field = fields_list.detect { |field| field.field_name == filter[:value] }
          self.entity_field = field.present? && !(field.class.to_s.in?(%w(Cmdb::NestedField Itil::ItTaskFormField ContactField)) ? field.default_field? : field.is_default_field? )
          self.evaluate_on = orginal_evaluate_on
          filter = transform_reader_filter(filter, business_object)
          self.entity_field = nil
          filter
        end
      elsif itam_reader_sources.include?(evaluate_type)
        transform_itam_fields(node_hash)
      end
      node_hash
    end

    def transform_itam_fields(node_hash) # Handles both native itam and advanced itam reader fields
      filters = node_hash.dig(:data, :any) || node_hash.dig(:data, :all)
      filters.each do |filter|
        orginal_evaluate_on = evaluate_on
        if filter[:parent_value].eql?('service_request_fields')
          transform_reader_sr_placeholder(filter)
        elsif filter.key?(:parent_value)
          self.evaluate_on = 'requester' if filter[:parent_value].eql?('requested_for_fields') || filter[:parent_value].eql?('requester_fields')
          field_type = :custom_lookup if filter[:lookup_type].present?
          filter[:value] = transform_field_name(filter[:value], field_type)
        else
          filter[:value] = transform_value(filter[:value], filter[:name].to_sym)
        end
        self.evaluate_on = orginal_evaluate_on
      end
      node_hash
    end

    # node_hash = {:cf_number_field=>"", :cf_checkbox=>"1", :cf_text=>"testiing", :cf_dropdown_field=>"2"}
    def transform_task_custom_fields(node_hash = {})
      task_custom_fields_hash = fetch_task_custom_fields
      node_hash.each_with_object({}) do |(field_name, field_value), hash|
        field = task_custom_fields_hash[field_name]
        next if field.blank?
        hash[field.api_name] = field.field_type.eql?(:custom_dropdown) ? (field.choices.find { |choice| choice.id.eql?(field_value) }&.api_name || field_value) : field_value
        construct_dependency(field)
      end.deep_symbolize_keys!
    end

    def fetch_task_custom_fields
      task_form_mod = module_name.to_s.include?('task') ? parent_entity : module_name
      Task::TaskFormHelper.task_form_fields(Account.current, task_form_mod).each_with_object({}) { |field, hash| hash[field.name] = field if field.custom }.with_indifferent_access
    end

    def transform_reader_filter(filter, business_object)
      return filter if filter.dig(:parent_value).eql?('reader')
      return transform_lego_field_ref(business_object, filter) if %w(input output subflow).include?(filter.dig(:parent_type))
      orginal_evaluate_on = evaluate_on
      if filter[:parent_value].eql?('service_request_fields')
        transform_reader_sr_placeholder(filter)
        filter = transform_lego_field_ref(business_object, filter)
      elsif filter.key?(:parent_value)
        self.evaluate_on = 'requester' if filter[:parent_value].eql?('requested_for_fields') || filter[:parent_value].eql?('requester_fields')
        self.evaluate_on = filter[:parent_value].split('_')[0] if module_field_type?(filter[:parent_value])
        field_type = :custom_lookup if filter[:lookup_type].present?
        filter[:value] = transform_field_name(filter[:value], field_type)
        transform_reader_nested_rules(filter)
      else
        filter = transform_lego_field_ref(business_object, filter)
      end
      self.evaluate_on = orginal_evaluate_on
      filter
    end

    def transform_bo_filter(business_object, n_data, node_type)
      retries = 0
      begin
        if business_object.present?
          if node_type.eql?(:condition)
            n_data = transform_lego_field_ref(business_object, n_data)
          else
            lego_field = business_object.lego_fields.find { |field| field.name.eql?(n_data[:value]) }
            construct_dependency(lego_field, n_data[:value], :LegoFieldConfiguration)
          end
        end
        n_data
      rescue => e
        retries += 1
        raise e if retries >= 3
        retry
      end
    end

    def fetch_object_type(n_data, node_type)
      return nil if n_data.blank? || n_data[:name].blank?
      key_name = n_data[:name]
      reader_node_id = node_type.eql?(:condition) ? n_data[:evaluate_on] : n_data[:parent_value]
      return nil if reader_node_id.blank?
      context_data = node_context_data&.dig(reader_node_id.to_i)
      return nil if context_data.blank?
      key_parts = key_name.to_s.split('.')
      return nil if key_parts.empty?
      context_data[key_parts.first]
    end

    def transform_sf_filter(n_data, node_type)
      return n_data if n_data.blank?
      object_type = fetch_object_type(n_data, node_type)
      return n_data if object_type.blank?
      object_name = object_type['name']
      object_value = object_type['value']
      return n_data if object_name.blank?
      case object_name
      when 'custom_objects'
        transform_custom_objects(n_data)
      when 'task_fields'
        original_evaluate_on = evaluate_on
        self.evaluate_on = 'task'
        transform_tcpr_fields(n_data, object_value)
        self.evaluate_on = original_evaluate_on
      when *MODULE_FIELD_TYPES
        original_evaluate_on = evaluate_on
        self.evaluate_on = object_name.split('_')[0]
        transform_tcpr_fields(n_data, object_value)
        self.evaluate_on = original_evaluate_on
      else
        transform_other_object_types(n_data, object_name)
      end
      n_data
    end

    def transform_loop_filter_evaluate_on(n_data, node_type)
      return n_data if n_data.blank?
      reader_node_id = node_type.eql?(:condition) ? n_data[:evaluate_on] : n_data[:parent_value]
      return nil if reader_node_id.blank?
      object_type = node_context_data&.dig(reader_node_id.to_i)
      return n_data if object_type.blank?
      object_name = object_type['name']
      object_value = object_type['value']
      return n_data if object_name.blank?
      case object_name
      when 'ticket', 'problem', 'change', 'release', 'task'
        transform_associated_entity_fields_evaluate_on(object_name, object_value)
      when 'task_fields', *MODULE_FIELD_TYPES
        self.evaluate_on = object_name.split('_')[0]
      end
      n_data
    end

    def transform_associated_entity_fields_evaluate_on(object_name, object_value)
      case object_value
      when 'tickets', 'minor_tickets', 'successor_tickets', 'tickets_caused', 'config_items'
        self.evaluate_on = 'ticket'
      when 'itil_changes', 'itil_change_causes'
        self.evaluate_on = 'change'
      when 'itil_problems'
        self.evaluate_on = 'problem'
      end
    end

    def transform_sf_action(n_data, node_type)
      return n_data if n_data.blank? || n_data[:value].blank? || n_data[:rule_type] != 'nested_rule'
      field_name_with_key = n_data[:value]
      key_parts = field_name_with_key.to_s.split('.')
      return if key_parts.length < 2
      key = key_parts.first
      field_name = key_parts[1]
      transformed_name = transform_field_name(field_name)
      n_data[:value] = "#{key}.#{transformed_name}"
      n_data[:name] = 'set_nested_fields'
      n_data[:category_name] = transformed_name
      # Handle nested rules safely
      if n_data[:nested_rules].is_a?(Array)
        n_data[:nested_rules].each do |nested_rule|
          next if nested_rule.blank? || nested_rule[:name].blank?
          nested_rule[:name] = transform_field_name(nested_rule[:name])
        end
      end
      n_data
    end

    def transform_tcpr_fields(n_data, object_value)
      if n_data[:rule_type].present?
        transform_tcpr_nested_fields(n_data)
      else
        transform_tcpr_dd_fields(n_data, object_value)
      end
    end

    def transform_tcpr_nested_fields(n_data)
      return if n_data[:name].blank?
      field_name_with_key = n_data[:name]
      key_parts = field_name_with_key.to_s.split('.')
      return if key_parts.length < 2
      key = key_parts.first
      field_name = key_parts[1]
      transformed_name = transform_field_name(field_name)
      n_data[:name] = "#{key}.#{transformed_name}"
      n_data[:value] = safe_transform_value(n_data[:value], transformed_name.to_sym)
      # Handle nested rules safely
      return unless n_data[:nested_rules].is_a?(Array)
      n_data[:nested_rules].each do |nested_rule|
        next if nested_rule.blank? || nested_rule[:name].blank?
        nested_field_parts = nested_rule[:name].to_s.split('.')
        next if nested_field_parts.length < 2
        nested_key = nested_field_parts.first
        nested_field_name = nested_field_parts[1]
        nested_transformed_name = transform_field_name(nested_field_name)
        nested_rule[:name] = "#{nested_key}.#{nested_transformed_name}"
        nested_rule[:value] = safe_transform_value(nested_rule[:value], nested_transformed_name.to_sym)
      end
    end

    def transform_tcpr_dd_fields(n_data, object_value)
      return if object_value.blank?
      if n_data[:value].is_a?(Array)
        n_data[:value] = n_data[:value].filter_map do |value|
          safe_transform_value(value, object_value.to_sym)
        end
      else
        n_data[:value] = safe_transform_value(n_data[:value], object_value.to_sym)
      end
    end

    def transform_custom_objects(n_data)
      return if n_data[:bo_id].blank?
      bo = Account.current&.business_objects&.find_by(id: n_data[:bo_id])
      return if bo.blank?
      n_data[:bo_id] = construct_dependency(bo, n_data[:bo_id], :BusinessObjectConfiguration).to_s
    end

    def transform_other_object_types(n_data, object_name)
      return if object_name.blank?
      if n_data[:value].is_a?(Array)
        n_data[:value] = n_data[:value].filter_map do |value|
          safe_transform_object_reference_value_by_type(object_name, value)
        end
      else
        n_data[:value] = safe_transform_object_reference_value_by_type(object_name, n_data[:value])
      end
    end

    def safe_transform_value(value, field_type)
      return value if value.blank?
      transform_value(value, field_type).to_s
    end

    def safe_transform_object_reference_value_by_type(object_name, value)
      return value if value.blank?
      transform_object_reference_value_by_type(object_name, value).to_s
    end

    def transform_reader_nested_rules(filter)
      return filter if filter[:nested_rules].blank?
      filter[:nested_rules].each do |nested_rule|
        nested_rule[:name] = nested_rule[:column_name] = transform_field_name(nested_rule[:name])
      end
    end

    def transform_lego_field_ref(business_object, filter)
      lego_field = business_object.lego_fields.find { |field| field.name.eql?(filter[:name]) }
      if filter[:parent_type].in?(%w(input output subflow))
        filter, field_dependency = [filter, [lego_field]]
      else
        filter, field_dependency = ::Itil::BusinessObject::ImLegoFieldsHelper.transform_cond_value(lego_field, filter.stringify_keys, true)
      end
      field_option_dependency(field_dependency)
      filter.symbolize_keys!
      filter[:nested_rules]&.each { |rule| rule.symbolize_keys! }
      filter
    end

    def field_option_dependency(field_dependencies)
      field_dependencies.each do |field_dep_model|
        construct_dependency(field_dep_model)
      end
    end

    def transform_reader_sr_placeholder(filter)
      item = Account.current.catalog_items.find_by(id: filter[:item_id])
      return filter if item.blank?

      item_field = sr_field_to_api_name(item.flat_fields, filter[:value])
      item_field_api_name = construct_dependency(item_field, filter[:value] ,:CatalogItemFormFieldConfiguration)
      return filter if item_field.blank?

      filter[:item_id] = construct_dependency(item)
      filter[:value] = item_field_api_name
      filter[:field_id] = item_field_api_name
      filter
    end

    def transform_credential_id(cred_hash)
      credential_id = cred_hash.dig(:data, :credential_id)
      return cred_hash if credential_id.blank?
      cred = Account.current.itil_credentials.find_by(id: credential_id)
      cred_hash[:data][:credential_id] = construct_dependency(cred, credential_id, :ItilCredentialConfiguration)
      cred_hash
    end

    def transform_trigger_webhook(n_data)
      return n_data if n_data[:credential_id].blank?
      cred = Account.current.itil_credentials.find_by(id: n_data[:credential_id])
      n_data[:credential_id] = construct_dependency(cred, n_data[:credential_id], :ItilCredentialConfiguration)
      n_data
    end

    def transform_created_at(n_data)
      bh_calendar = Workspace.current.business_calendar.find_by(id: n_data[:business_hours_id])
      n_data[:business_hours_id] = { bh_api_name: construct_dependency(bh_calendar, n_data[:business_hours_id], :BusinessCalendarConfiguration), ws_api_name: bh_calendar&.workspace&.api_name }
    end

    def transform_business_hours_id(timer_hash)
      timer_hash[:data][:based_on].stringify_keys!
      bh_id = timer_hash.dig(:data, :based_on, 'type_id')
      return timer_hash if bh_id.blank?
      bh_calendar = Workspace.current.business_calendar.find_by(id: bh_id)
      timer_hash[:data][:based_on]['type_id'] = { bh_api_name: construct_dependency(bh_calendar, bh_id, :BusinessCalendarConfiguration), ws_api_name: bh_calendar&.workspace&.api_name }
      timer_hash
    end

    def transform_sr_fields_email(n_data, n_data_key)
      transform_catalog_items_data(n_data, n_data_key) do |_item_id, item_field_data, fields|
        item_field_data.each do |item_field|
          field = fields.detect { |field| field.name.eql?(item_field['value']) }
          field = sr_field_to_api_name(fields, item_field['value'])
          field_api_name = construct_dependency(field, item_field['value'] ,:CatalogItemFormFieldConfiguration)
          next if field.blank?
          item_field['value'] = field_api_name
        end
      end
    end

    def transform_sr_fields(n_data)
      n_data.deep_symbolize_keys!
      return n_data if n_data[:sr_lookup_fields].blank?

      transform_catalog_items_data(n_data, :sr_lookup_fields) do |_item_id, item_field_data, fields|
        if item_field_data.is_a?(Hash)
          transform_catalog_item_field_data(n_data, item_field_data, fields)
        elsif item_field_data.is_a?(Array)
          item_field_data.each do |item_field|
            transform_catalog_item_field_data(n_data, item_field, fields)
          end
        end
      end
    end

    def transform_update_ticket_due_by(n_data)
      n_data.deep_symbolize_keys!
      return n_data if n_data[:sr_fields].blank?

      transform_catalog_items_data(n_data, :sr_fields) do |item_id, item_field_data, fields|
        n_data[:item_id] = item_id
        transform_catalog_item_field_data(n_data, item_field_data, fields)
      end
    end

    def transform_catalog_items_data(n_data, node_key, &block)
      sr_data = n_data[node_key]
      new_sr_data = {}
      sr_data.each do |item_id, item_field_data|
        sr_item, fields = fetch_catalog_item_id_fields(item_id)
        next if sr_item.blank?

        item_id = construct_dependency(sr_item)
        yield(item_id, item_field_data, fields)

        new_sr_data[item_id] = item_field_data
      end
      n_data[node_key] = new_sr_data
      n_data
    end

    # this method is used to transform catalog sr_lookup_fields , sr_fields and similar str data
    def  transform_catalog_item_field_data(n_data, item_field_data, fields)
      field = sr_field_to_api_name(fields, item_field_data[:value])
      field_api_name = construct_dependency(field, item_field_data[:value] ,:CatalogItemFormFieldConfiguration)

      return n_data if field.blank?

      modify_in_value(n_data, field_api_name, item_field_data[:value])
      item_field_data[:value] = field_api_name
    end

    def transform_catalog_field_value(field_value, field)
      if field_value.is_a?(Array)
        field_value.map! { |val| catalog_item_field_choice(field, val) }
      elsif field_value.present?
        field_value = catalog_item_field_choice(field, field_value)
      end
      field_value
    end

    def catalog_item_field_choice(field, value)
      if field.field_type.eql?('custom_multi_select_dropdown')
        field.choices.detect { |choice| choice.id.to_s.eql?(value) }&.internal_name || value
      else
        field.choices.detect { |choice| choice.value.eql?(value) }&.internal_name || value
      end
    end

    def sr_field_to_api_name(fields, field_name)
      fields.find { |field| field.name.eql?(field_name) }
    end

    def fetch_catalog_item_id_fields(item_id)
      sr_item = Account.current.catalog_items.find_by(id: item_id.to_s)
      construct_dependency(sr_item, item_id, :CatalogItemConfiguration)
      fields = sr_item&.flat_fields || {}
      return sr_item, fields
    end

    def extract_field_name(n_data)
      field_parts = n_data[:name].to_s.split('___')
      if field_parts[0] == 'append' || field_parts[0] == 'remove'
        field_parts[1].to_s
      else
        field_parts[0].to_s
      end
    end

    def modify_in_value(item, new_value, old_value)
      if item[:value].is_a?(Array)
        val_index = item[:value].index(old_value)
        item[:value][val_index] = new_value
      elsif item[:value].eql?(old_value)
        item[:value] = new_value
      end
    end

    def transform_sr_field_refs(n_data)
      n_data.deep_symbolize_keys!
      cat_item = cat_item_by_id(n_data[:item_id])
      return n_data if cat_item.blank?
      case
      when n_data[:field_type] == 'nested_field' || n_data[:nested_rules].present?
        transform_req_item_nested_field_subcon(cat_item, n_data)
      when n_data[:data_source].to_s.starts_with?('bo_')
        transform_req_item_bo_lookup_subcon(cat_item, n_data)
      when %w(custom_multi_lookup).include?(n_data[:field_type])
        transform_req_item_lookup_subcon(cat_item, n_data)
      when %w(custom_multi_select_dropdown).include?(n_data[:field_type])
        transform_req_item_dropdown_subcon(cat_item, n_data)
      else
        transform_req_item_subcon(cat_item, n_data)
      end
      construct_dependency(cat_item, n_data[:item_id], :CatalogItemConfiguration)
      tuple_key = InstanceManagement::Utils.key_by_item_and_ws_api_names(cat_item.entity_api_name, cat_item.workspace.entity_api_name)
      n_data[:item_id] = tuple_key
      n_data
    end

    # {:subconditions=>
    #   {"28792279"=>
    #     [{:name=>"cf_text_102237623",
    #       :operator=>"is",
    #       :value=>"hello",
    #       :field_type=>"custom_text"}],
    #    "28792906"=>
    #     [{:name=>"cf_datetime_102237623",
    #       :operator=>"is_not",
    #       :value=>"due_by",
    #       :rhs_field_type=>"date_time",
    #       :rhs_parent_value=>"alert",
    #       :rhs_multilevel_key=>"Primary Alert Fields",
    #       :rhs_multilevel_label=>"Primary Alert Fields.Due date",
    #       :field_type=>"custom_date"}]}}

    def transform_requested_catalog_items(node_data)
      return node_data if node_data[:subconditions].blank?

      keys = node_data[:subconditions].keys
      keys.each do |lhs_cat_item_id|
        cat_item_subconditions_data = node_data[:subconditions].delete(lhs_cat_item_id)
        lhs_cat_item, error = transform_subcon_cat_item_id(lhs_cat_item_id, {lhs_cat_item_id => cat_item_subconditions_data})
        if error
          id_with_mark = InstanceManagement::Utils.apply_not_transformed_mark(lhs_cat_item_id)
          node_data[:subconditions][id_with_mark] = cat_item_subconditions_data
          next
        end

        cat_item_subconditions_data.each do |cat_item_subcondition|
          case
          when cat_item_subcondition[:field_type] == 'nested_field' || cat_item_subcondition[:nested_rules].present?
            transform_req_item_nested_field_subcon(lhs_cat_item, cat_item_subcondition)

          when cat_item_subcondition[:data_source].to_s.starts_with?('bo_')
            transform_req_item_bo_lookup_subcon(lhs_cat_item, cat_item_subcondition)

          when %w(custom_lookup_bigint custom_multi_lookup).include?(cat_item_subcondition[:field_type])
            transform_req_item_lookup_subcon(lhs_cat_item, cat_item_subcondition)

          when %w(custom_dropdown custom_multi_select_dropdown).include?(cat_item_subcondition[:field_type])
            transform_req_item_dropdown_subcon(lhs_cat_item, cat_item_subcondition)

          when cat_item_subcondition[:field_type] == 'custom_date' || cat_item_subcondition[:rhs_parent_value].present?
            case cat_item_subcondition[:rhs_parent_value]
            when 'service_request_fields'
              transform_req_item_service_req_subcon(lhs_cat_item, cat_item_subcondition)

            when 'ticket'
              transform_req_item_ticket_subcon(lhs_cat_item, cat_item_subcondition)

            when 'requester', 'requested_for'
              transform_req_item_user_subcon(lhs_cat_item, cat_item_subcondition)

            when 'task'
              transform_req_item_task_subcon(lhs_cat_item, cat_item_subcondition)

            else
              transform_req_item_subcon(lhs_cat_item, cat_item_subcondition)
            end
          else
            transform_req_item_subcon(lhs_cat_item, cat_item_subcondition)
          end
        end

        tuple_key = InstanceManagement::Utils.key_by_item_and_ws_api_names(lhs_cat_item.entity_api_name, lhs_cat_item.workspace.entity_api_name)
        node_data[:subconditions][tuple_key] = cat_item_subconditions_data
      end
    end

    # {:name=>"cf_text_102237623",
    #  :operator=>"is",
    #  :value=>"hello",
    #  :field_type=>"custom_text"}

    def transform_req_item_subcon(lhs_cat_item, cat_item_subcondition)
      lhs_cat_item_field, error = transform_subcon_cat_item_field_key(:name, lhs_cat_item, cat_item_subcondition)
      return if error || !lhs_cat_item_field

      # fallback when the field types are absent
      case
      when lhs_cat_item_field.choices.present?
        ::Utils::TaggedLogger.info('message = Field type absent in condition but item field choices exist '\
          "| field_name = #{lhs_cat_item_field.name} | subcondition_data = #{cat_item_subcondition.inspect}",
          'WorkflowNodeTransformation', 'Subconditions')

        cat_item_subcondition[:value] = transform_catalog_field_value(cat_item_subcondition[:value], lhs_cat_item_field)
      when LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY.key?(lhs_cat_item_field.data_source)
        ::Utils::TaggedLogger.info('message = Field type absent in condition but item field data source exists '\
          "| field_name = #{lhs_cat_item_field.name} | subcondition_data = #{cat_item_subcondition.inspect}",
          'WorkflowNodeTransformation', 'Subconditions')

        cat_item_subcondition[:value] = transform_value(cat_item_subcondition[:value], LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[lhs_cat_item_field.data_source])
      end
    end

    # {:name=>"cf_nested1_102237623",
    #  :operator=>"is",
    #  :field_type=>"nested_field",
    #  :value=>"alphanum-1",
    #  :rule_type=>"nested_rule",
    #  :nested_rules=>
    #   [{:name=>"cf_04_nested2_102237623", :value=>"alphanum-a"},
    #    {:name=>"cf_03_nested3_102237623", :value=>"alphanum-1a"}]}

    def transform_req_item_nested_field_subcon(lhs_cat_item, cat_item_subcondition)
      lhs_cat_item_field, error = transform_subcon_cat_item_field_key(:name, lhs_cat_item, cat_item_subcondition)
      return if error || !lhs_cat_item_field

      cat_item_subcondition[:value] = transform_catalog_field_value(cat_item_subcondition[:value], lhs_cat_item_field)
      lhs_nested_fields = lhs_cat_item_field.nested_fields
      cat_item_subcondition[:nested_rules].each do |nested_rule|
        lhs_nested_field = lhs_nested_fields.detect { |f| f.name == nested_rule[:name] }

        if lhs_nested_field.present?
          nested_rule[:name] = construct_dependency(lhs_nested_field, nested_rule[:name], :CatalogItemFormFieldConfiguration)
          nested_rule[:value] = transform_catalog_field_value(nested_rule[:value], lhs_nested_field)
        else
          InstanceManagement::Utils.log_missing_cat_item_field_in_subcondition(lhs_cat_item.id, nested_rule[:name],
            nested_rule, 'WorkflowNodeTransformation')
          nested_rule[:name] = InstanceManagement::Utils.apply_not_transformed_mark(nested_rule[:name])
        end
      end
    end

    # {:name=>"multilookup_102237623",      |  {:name=>"cf_lookup_102237623",
    #  :operator=>"includes_any",           |   :operator=>"includes",
    #  :value=>["15541147", "15624313"],    |   :value=>["11644503", "11644511"],
    #  :field_type=>"custom_multi_lookup",  |   :field_type=>"custom_lookup_bigint",
    #  :getter=>"lookup_field",             |   :getter=>"lookup_field",
    #  :data_source=>"all_users"}           |   :data_source=>"locations"}

    def transform_req_item_lookup_subcon(lhs_cat_item, cat_item_subcondition)
      lhs_cat_item_field, error = transform_subcon_cat_item_field_key(:name, lhs_cat_item, cat_item_subcondition)
      return if error || !lhs_cat_item_field

      field_name = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[lhs_cat_item_field.data_source] || LookupFields::Constants::ITAM_DATA_SOURCES_TOKEN_BY_KEY[lhs_cat_item_field.data_source]
      cat_item_subcondition[:value] = transform_value(cat_item_subcondition[:value], field_name)
    end

    # {:name=>"multdropdown_102237623",               |   {:name=>"cf_dropdown_102237623",
    #  :operator=>"includes_any",                     |    :operator=>"is",
    #  :value=>                                       |    :value=>"alpha-a",
    #   ["286ba690-52f8-445e-a9df-d53621f60e65",      |    :field_type=>"custom_dropdown"}
    #    "62ffdbd8-1078-4346-a033-a5ae9ce9950b"],     |
    #  :field_type=>"custom_multi_select_dropdown",   |
    #  :getter=>"multi_select_field"}

    def transform_req_item_dropdown_subcon(lhs_cat_item, cat_item_subcondition)
      lhs_cat_item_field, error = transform_subcon_cat_item_field_key(:name, lhs_cat_item, cat_item_subcondition)
      return if error || !lhs_cat_item_field

      cat_item_subcondition[:value] = transform_catalog_field_value(cat_item_subcondition[:value], lhs_cat_item_field)
    end

    # {:name=>"cf_catalogitemlookup_102237623",   |  {:name=>"catalogitemmultilookup_102237623",
    #  :operator=>"includes",                     |   :operator=>"includes_any",
    #  :value=>["1"],                             |   :value=>["1", "2"],
    #  :field_type=>"custom_lookup_bigint",       |   :field_type=>"custom_multi_lookup",
    #  :getter=>"lookup_field",                   |   :getter=>"lookup_field",
    #  :data_source=>"bo_661000835"}              |   :data_source=>"bo_661000835"}

    def transform_req_item_bo_lookup_subcon(lhs_cat_item, cat_item_subcondition)
      lhs_cat_item_field, error = transform_subcon_cat_item_field_key(:name, lhs_cat_item, cat_item_subcondition)
      return if error || !lhs_cat_item_field

      bo_id = cat_item_subcondition[:data_source].to_s[3..-1].to_i
      bo = Account.current.business_objects.find_by(id: bo_id)

      if bo.present?
        cat_item_subcondition[:bo_api_name] = construct_dependency(bo, bo_id, :BusinessObjectConfiguration)
      else
        ::Utils::TaggedLogger.info("message = Custom Object referred in subcondion was not found | bo_id = #{bo_id.inspect} "\
          "| subcondition_data = #{cat_item_subcondition.inspect}", 'WorkflowNodeTransformation', 'Subconditions')
      end
    end

    # {:name=>"cf_date1_1",
    #  :operator=>"is",
    #  :value=>"cf_date3_1",
    #  :sr_fields=>{"19"=>{"name"=>"Adobe indesign.date3", "value"=>"cf_date3_1"}},
    #  :rhs_parent_value=>"service_request_fields",
    #  :rhs_field_type=>"date",
    #  :rhs_item_id=>"19",
    #  :field_type=>"custom_date"}

    def transform_req_item_service_req_subcon(lhs_cat_item, cat_item_subcondition)
      lhs_cat_item_field, error = transform_subcon_cat_item_field_key(:name, lhs_cat_item, cat_item_subcondition)
      return if error || !lhs_cat_item_field

      rhs_cat_item, error = transform_subcon_cat_item_id(cat_item_subcondition[:rhs_item_id], cat_item_subcondition)
      if error
        cat_item_subcondition[:rhs_item_id] = InstanceManagement::Utils.apply_not_transformed_mark(cat_item_subcondition[:rhs_item_id])
        return
      end

      cat_item_subcondition[:rhs_item_id] =
        InstanceManagement::Utils.key_by_item_and_ws_api_names(rhs_cat_item.entity_api_name, rhs_cat_item.workspace.entity_api_name)
      rhs_cat_item_field, error = transform_subcon_cat_item_field_key(:value, rhs_cat_item, cat_item_subcondition)
      return if error || !rhs_cat_item_field || cat_item_subcondition[:sr_fields].blank?

      # {:sr_fields=>{"19"=>{"name"=>"Adobe indesign.date3", "value"=>"cf_date3_1"}}}
      keys = cat_item_subcondition[:sr_fields].keys
      keys.each do |sr_field_item_id|
        sr_field_data = cat_item_subcondition[:sr_fields].delete(sr_field_item_id)

        sr_field_cat_item, error = transform_subcon_cat_item_id(sr_field_item_id, sr_field_data)
        if error
          id_with_mark = InstanceManagement::Utils.apply_not_transformed_mark(sr_field_item_id)
          cat_item_subcondition[:sr_fields][id_with_mark] = sr_field_data
          next
        end

        transform_subcon_cat_item_field_key('value', sr_field_cat_item, sr_field_data)
        tuple_key = InstanceManagement::Utils.key_by_item_and_ws_api_names(sr_field_cat_item.entity_api_name, sr_field_cat_item.workspace.entity_api_name)
        cat_item_subcondition[:sr_fields][tuple_key] = sr_field_data
      end
    end

    # {:name=>"cf_date_102237623",
    #  :operator=>"is",
    #  :value=>"date_102237623",
    #  :rhs_field_type=>"date",
    #  :rhs_parent_value=>"ticket",
    #  :rhs_multilevel_key=>"Ticket Fields",
    #  :rhs_multilevel_label=>"Ticket Fields.date",
    #  :field_type=>"custom_date"}

    def transform_req_item_ticket_subcon(lhs_cat_item, cat_item_subcondition)
      lhs_cat_item_field, error = transform_subcon_cat_item_field_key(:name, lhs_cat_item, cat_item_subcondition)
      return if error || !lhs_cat_item_field

      cat_item_subcondition[:value], result = InstanceManagement::Utils.test_transform_static_field(cat_item_subcondition[:value])
      return if result

      rhs_ticket_field = Workspace.current.all_ticket_fields_from_cache.detect { |f| f.name == cat_item_subcondition[:value] }
      rhs_ticket_field ||= begin
        ::Utils::TaggedLogger.info('message = Trying to find Ticket field post clearing cache', 'WorkflowNodeTransformation', 'Subconditions')
        Workspace.current.clear_all_ticket_fields_from_cache
        Workspace.current.all_ticket_fields_from_cache.detect { |f| f.name == cat_item_subcondition[:value] }
      end

      if rhs_ticket_field.present?
        rhs_ticket_field_api_name = construct_dependency(rhs_ticket_field, cat_item_subcondition[:value], :TicketFieldConfiguration)
        cat_item_subcondition[:value] =
          InstanceManagement::Utils.key_by_item_and_ws_api_names(rhs_ticket_field_api_name, rhs_ticket_field.workspace.entity_api_name)
      else
        ::Utils::TaggedLogger.info("message = Ticket field in sub condition was not found | field_name = #{cat_item_subcondition[:value].inspect} "\
          "| subcondition_data = #{cat_item_subcondition.inspect}", 'WorkflowNodeTransformation', 'Subconditions')
        cat_item_subcondition[:value] = InstanceManagement::Utils.apply_not_transformed_mark(cat_item_subcondition[:value])
      end
    end

    # {:name=>"cf_date_102237623",                          |  {:name=>"cf_date_102237623",
    #  :operator=>"greater_than",                           |   :operator=>"less_than_or_eql",
    #  :value=>"cf_date",                                   |   :value=>"cf_date",
    #  :rhs_field_type=>"date",                             |   :rhs_field_type=>"date",
    #  :rhs_parent_value=>"requested_for",                  |   :rhs_parent_value=>"requester",
    #  :rhs_multilevel_key=>"Requested For Fields",         |   :rhs_multilevel_key=>"Requester Fields",
    #  :rhs_multilevel_label=>"Requested For Fields.date",  |   :rhs_multilevel_label=>"Requester Fields.date",
    #  :field_type=>"custom_date"}                          |   :field_type=>"custom_date"}

    def transform_req_item_user_subcon(lhs_cat_item, cat_item_subcondition)
      lhs_cat_item_field, error = transform_subcon_cat_item_field_key(:name, lhs_cat_item, cat_item_subcondition)
      return if error || !lhs_cat_item_field

      cat_item_subcondition[:value], result = InstanceManagement::Utils.test_transform_static_field(cat_item_subcondition[:value])
      return if result

      rhs_user_field = Account.current.contact_form.contact_fields_from_cache.detect { |f| f.name == cat_item_subcondition[:value] }
      rhs_user_field ||= begin
        ::Utils::TaggedLogger.info('message = Trying to find User field post clearing cache', 'WorkflowNodeTransformation', 'Subconditions')
        Account.current.contact_form.clear_contact_fields_cache
        Account.current.contact_form.contact_fields_from_cache.detect { |f| f.name == cat_item_subcondition[:value] }
      end

      if rhs_user_field.present?
        cat_item_subcondition[:value] = construct_dependency(rhs_user_field, cat_item_subcondition[:value], :UserFieldConfiguration)
      else
        ::Utils::TaggedLogger.info("message = User field in sub condition was not found | field_name = #{cat_item_subcondition[:value].inspect} "\
          "| subcondition_data = #{cat_item_subcondition.inspect}", 'WorkflowNodeTransformation', 'Subconditions')
        cat_item_subcondition[:value] = InstanceManagement::Utils.apply_not_transformed_mark(cat_item_subcondition[:value])
      end
    end

    # {:name=>"cf_date2_1",                           |  {:name=>"cf_date2_1",
    #  :operator=>"greater_than",                     |   :operator=>"is_not",
    #  :value=>"cf_datetime",                         |   :value=>"planned_start_date",
    #  :rhs_field_type=>"date_time",                  |   :rhs_field_type=>"date_time",
    #  :rhs_parent_value=>"task",                     |   :rhs_parent_value=>"task",
    #  :rhs_multilevel_key=>"Task Fields",            |   :rhs_multilevel_key=>"Task Fields",
    #  :rhs_multilevel_label=>"Task Fields.datetime", |   :rhs_multilevel_label=>"Task Fields.Planned Start Date",
    #  :field_type=>"custom_date"}                    |   :field_type=>"custom_date"}

    def transform_req_item_task_subcon(lhs_cat_item, cat_item_subcondition)
      lhs_cat_item_field, error = transform_subcon_cat_item_field_key(:name, lhs_cat_item, cat_item_subcondition)
      return if error || !lhs_cat_item_field

      cat_item_subcondition[:value], result = InstanceManagement::Utils.test_transform_static_field(cat_item_subcondition[:value])
      return if result

      rhs_task_field = Account.current.task_fields_from_cache(:ticket).detect { |f| f.name == cat_item_subcondition[:value] }
      rhs_task_field ||= begin
        ::Utils::TaggedLogger.info('message = Trying to find Task field post clearing cache', 'WorkflowNodeTransformation', 'Subconditions')
        Account.current.clear_task_fields_from_cache(:ticket)
        Account.current.task_fields_from_cache(:ticket).detect { |f| f.name == cat_item_subcondition[:value] }
      end

      if rhs_task_field.present?
        cat_item_subcondition[:value] = construct_dependency(rhs_task_field, cat_item_subcondition[:value], :TicketTaskFieldConfiguration)
      else
        ::Utils::TaggedLogger.info("message = Task field in sub condition was not found | field_name = #{cat_item_subcondition[:value].inspect} "\
          "| subcondition_data = #{cat_item_subcondition.inspect}", 'WorkflowNodeTransformation', 'Subconditions')
        cat_item_subcondition[:value] = InstanceManagement::Utils.apply_not_transformed_mark(cat_item_subcondition[:value])
      end
    end

    def transform_subcon_cat_item_field_key(key, cat_item, subcondition)
      subcondition[key], result = InstanceManagement::Utils.test_transform_static_field(subcondition[key])
      return [nil, false] if result

      cat_item_field = cat_item.flat_fields.detect { |f| f.name == subcondition[key] }
      if cat_item_field.present?
        subcondition[key] = construct_dependency(cat_item_field, subcondition[key], :CatalogItemFormFieldConfiguration)
        [cat_item_field, false]
      else
        InstanceManagement::Utils.log_missing_cat_item_field_in_subcondition(cat_item.id, subcondition[key],
          subcondition, 'WorkflowNodeTransformation')
        subcondition[key] = InstanceManagement::Utils.apply_not_transformed_mark(subcondition[key])
        [nil, true]
      end
    end

    def transform_subcon_cat_item_id(cat_item_id, subconditions_data)
      cat_item = cat_item_by_id(cat_item_id)
      if cat_item.present?
        construct_dependency(cat_item, cat_item_id, :CatalogItemConfiguration)
        [cat_item, false]
      else
        InstanceManagement::Utils.log_missing_cat_item_in_subcondition(cat_item_id, subconditions_data, 'WorkflowNodeTransformation')
        [nil, true]
      end
    end

    def cat_items_lfu
      @_cat_items_lfu ||= ::Utils::Lfu.new(20)
    end

    def cat_item_by_id(item_id)
      item_id = item_id.to_s
      item = cat_items_lfu.get(item_id)
      item || begin
        t = Account.current.catalog_items.active.find_by(id: item_id)
        t && cat_items_lfu.put(item_id, t)
        t
      end
    end

    def transform_object_reference(fs_object, type)
      return if fs_object.blank?
      fs_object_value = fs_object.dig(:value) || fs_object.dig('value')
      fs_object_name = fs_object.dig(:name) || fs_object.dig('name')
      return if fs_object_value.blank? || fs_object_name.blank?
      transformed_value = transform_field_value_by_type(fs_object_name, fs_object_value)
      return if transformed_value.blank?
      # Handle both symbol and string keys as subflow def uses symbol key and workflow node uses string key
      [:value, 'value'].each do |key|
        fs_object[key] = transformed_value.to_s if fs_object.key?(key)
      end
    end

    def transform_evaluate_on(output_value, output)
      return output_value if output_value.blank? || !output_value.is_a?(Hash)
      normalized_output = output_value.transform_keys(&:to_sym)
      evaluate_type = normalized_output[:evaluate_type]
      evaluate_on = normalized_output[:evaluate_on]
      transformed_value = transform_field_value_by_type(evaluate_type, evaluate_on)
      if transformed_value.present?
        transformed_value_str = transformed_value.to_s
        # Handle both symbol and string keys as subflow def uses symbol key and workflow node uses string key
        [:evaluate_on, 'evaluate_on'].each do |key|
          output_value[key] = transformed_value_str if output_value.key?(key)
        end
      end
      normalized_output = output_value.transform_keys(&:to_sym)
      transform_evaluate_on_condition_value(normalized_output, output).as_json
    end

    def transform_evaluate_on_condition_value(output_value, output)
      orginal_evaluate_on = evaluate_on
      if output_value.dig(:parent_type).eql?('reader')
        reader_node_id = output_value[:parent_node_id]
        business_object = node_context_data.dig(reader_node_id.to_i, :bo)
        if business_object.present?
          lego_field = business_object.lego_fields.find { |field| field.name.eql?(output_value[:value]) }
          construct_dependency(lego_field, output_value[:value], :LegoFieldConfiguration)
        end
      elsif output_value.dig(:parent_value).eql?('service_request_fields')
        transform_reader_sr_placeholder(output_value)
      elsif output_value.dig(:parent_value).present?
        self.evaluate_on = 'requester' if output_value[:parent_value].eql?('requested_for_fields') || output_value[:parent_value].eql?('requester_fields')
        self.evaluate_on = output_value[:parent_value].split('_')[0] if module_field_type?(output_value[:parent_value])
        field_type = :custom_lookup if output_value[:lookup_type].present?
        output_value[:value] = transform_field_name(output_value[:value], field_type)
        transform_reader_nested_rules(output_value)
      else
        fs_object_value = output_value.dig(:value)
        fs_object_name = output_value.dig(:evaluate_type)
        return unless (fs_object_value.present? && fs_object_name.present?) || (output.dig(:type).to_s.eql?(Workflow::SubflowDef::DATA_TYPES[:fs_object].to_s))
        transformed_value = transform_object_reference_value_by_type(fs_object_name, fs_object_value)
        output_value[:value] = transformed_value if transformed_value.present?
      end
      self.evaluate_on = orginal_evaluate_on
      output_value
    end

    def transform_object_reference_value_by_type(object_type, value)
      object_config = get_object_configuration(object_type)
      return nil if object_config.blank?
      model = object_config[:association].constantize.find_by(id: value)
      construct_dependency(model, value, object_config[:configuration_type])
    end

    def transform_field_value_by_type(field_type, field_value)
      orginal_evaluate_on = evaluate_on
      transformed_value = case field_type
      when 'custom_objects'
        co_id = field_value
        custom_object = Account.current.business_objects.find_by(id: co_id)
        construct_dependency(custom_object, co_id, :BusinessObjectConfiguration)
      when 'task_fields'
        self.evaluate_on = 'task'
        task_form_mod = module_name.to_s.include?('task') ? parent_entity : module_name
        task_fields = Task::TaskFormHelper.task_form_fields(Account.current, task_form_mod)
        task_field = task_fields.find { |field| field.name.to_s == field_value.to_s }
        return field_value if task_field.blank?
        transform_field_to_api_name(task_field.name, task_field.field_type)
      when *MODULE_FIELD_TYPES
        self.evaluate_on = field_type.split('_')[0]
        module_fields = field_type.to_sym.eql?(:ticket_fields) ? Workspace.current.active_ticket_fields_from_cache : Workspace.current.safe_send("#{field_type}_from_cache")
        module_field = module_fields.find { |field| field.name.to_s == field_value.to_s }
        return field_value if module_field.blank?
        transform_field_to_api_name(module_field.name, module_field.field_type)
      end
      self.evaluate_on = orginal_evaluate_on
      transformed_value
    end
  end
end
# rubocop:enable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Metrics/MethodLength, Metrics/AbcSize, Cop/CopDisableFinder
