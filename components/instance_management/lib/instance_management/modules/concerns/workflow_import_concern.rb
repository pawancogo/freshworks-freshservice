# frozen_string_literal: true
module InstanceManagement
  module Modules
    module Concerns
      module WorkflowImportConcern
        extend ActiveSupport::Concern
        include InstanceManagement::Modules::Concerns::WorkflowEventImportConcern
        include InstanceManagement::Modules::Concerns::WorkflowNodeImportConcern
        include Admin::WorkflowsHelper

        attr_accessor :evaluate_on, :entity_field, :node_context_data, :loop_context_data, :evaluate_on_loop_context

        GROUP_DEFAULT_VALUE = %w(--  0 agent_group cab_agents cab_data)
        DEFAULT_VALUE = %w(-- wf_reporting_manager reporting_manager_id)

        def scoper
          scope = if workflow_type.to_s.eql?(Workflow::Constants::SCHEDULED_WF_TYPE)
            :all_scheduled_workflows
          elsif workflow_type.to_s.eql?(Workflow::Constants::SUBFLOW_TYPE)
            :all_subflows
          else
            :all_event_workflows
          end
          Workspace.current.ws_workflows.exclude_deleted.safe_send(scope).where(module_id: Workflow::WF_MODULES_LIST[module_name.to_s]).where('status in (?, ?) OR (status = ? AND parent_id is NULL)', Workflow::STATES[:active], Workflow::STATES[:inactive], Workflow::STATES[:draft]).includes(:last_updated_user).order(status: :asc).order(position: :asc)
        end

        def export(model)
          WorkflowBlueprint.render_as_hash(model, view: :config_export)
        end

        def import_old(wrk_flow, api_name, model_hash, import_options = {})
          workflow = parent_workflow = scoper.find_or_initialize_by({api_name: api_name})
          raise InstanceManagement::Exceptions::ImportValidationException.new('Validation Error workflow is activated in target account') if model_hash[:status].eql?(Workflow::STATES[:draft]) && !parent_workflow.new_record? && !parent_workflow.draft?
          resolve_activation_deactivation_meta(model_hash, workflow)
          child_model_hash = model_hash.delete(:child_workflow)
          model_hash.delete(:position) if selective_sync?
          workflow = scoper.new({api_name: api_name})
          ActiveRecord::Base.transaction do
            child_workflow = parent_workflow.child_workflow
            child_workflow&.destroy
            import_base(model_hash, workflow, parent_workflow)
            import_draft(child_model_hash, child_workflow, workflow)
          end
          import_result(:completed, workflow)
        end

        def can_update_workflow(workflow)
          return true if workflow.new_record?
          if workflow.subflow? || workflow.loop_block?
            !get_non_editable_workflows_from_redis.keys.flatten.include?(workflow.id.to_s)
          else
            !get_non_editable_workflows_from_redis.values.flatten.include?(workflow.id)
          end
        end

        def import(wrk_flow, api_name, model_hash, import_options = {})
          child_model_hash = model_hash.delete(:child_workflow)

          epwf = scoper.find_or_initialize_by({api_name: api_name}) # existing parent workflow
          epwf_is_new = epwf.new_record?
          ecwf = epwf.child_workflow # existing child workflow

          unless can_update_workflow(epwf)
            wf_type = (epwf.subflow? || epwf.loop_block?) ? 'subflow' : 'workflow'
            raise InstanceManagement::Exceptions::ImportValidationException.new("#{wf_type}_update_in_progress")
          end
          ve = InstanceManagement::Exceptions::ImportValidationException.new('Validation Error workflow is activated in target account')
          model_hash[:status].eql?(Workflow::STATES[:draft]) && !epwf_is_new && !epwf.draft? && (raise ve)

          resolve_activation_deactivation_meta(model_hash, epwf)

          npwf = scoper.new # new parent workflow
          npwf_loop_context_data = build_from_export(npwf, model_hash)
          npwf.api_name = api_name

          ncwf = nil
          if child_model_hash.present?
            ncwf = scoper.new # new child workflow
            ncwf_loop_context_data = build_from_export(ncwf, child_model_hash)
            ncwf.api_name = ecwf&.api_name
          end

          if selective_sync?
            npwf.position = nil
            !epwf_is_new && !epwf.draft? && (npwf.position = epwf.position)
            npwf.active? && (npwf.position ||= scoper.maximum(:position).to_i + 1)
          end

          st = DateTime.now.strftime('%Q').to_i
          begin
            ActiveRecord::Base.transaction do
              ecwf&.destroy!
              unless epwf_is_new
                if epwf.draft?
                  epwf.destroy!
                else
                  npwf.parent_id = epwf.id
                  archive_parent(epwf)
                end
              end
              npwf.save!
              if npwf_loop_context_data.present?
                npwf_loop_context_data.each do |loop_context|
                  wf_node = loop_context[:wf_node]
                  loop_workflow = loop_context[:workflow]
                  loop_workflow.name = "#{npwf.id} - #{loop_workflow.name.split(' - ', 3).last(2).join(' - ')}"
                  loop_workflow.save!
                  npwf.nodes.find_by(wf_node: wf_node)&.build_node_mapping(subflow_id: loop_workflow.id)&.save!
                end
              end
              if ncwf
                ncwf.parent_id = npwf.id
                ncwf.save!
                if ncwf_loop_context_data.present?
                  ncwf_loop_context_data.each do |loop_context|
                    wf_node = loop_context[:wf_node]
                    loop_workflow = loop_context[:workflow]
                    loop_workflow.name = "#{ncwf.id} - #{loop_workflow.name.split(' - ', 3).last(2).join(' - ')}"
                    loop_workflow.save!
                    ncwf.nodes.find_by(wf_node: wf_node)&.build_node_mapping(subflow_id: loop_workflow.id)&.save!
                  end
                end
              end
            end
          ensure
            ::Utils::TaggedLogger.info("message = transaction took #{DateTime.now.strftime('%Q').to_i - st} ms")
          end
          im_publish_to_central(npwf, epwf_is_new)

          import_result(:completed, npwf)
        end

        def build_from_export(workflow, exp)
          self.loop_context_data = []
          workflow.additional_config = transform_yaml_to_hash(exp.delete(:additional_config))
          resolve_workflow_data(exp, workflow)
          build_workflow_event_associations(workflow, exp.delete(:events))
          build_subflow_def_associations(workflow, exp.delete(:subflow_defs))
          workflow.assign_attributes(exp)
          loop_context_data
        end

        def import_base(model_hash, workflow, parent_workflow)
          workflow.additional_config = transform_yaml_to_hash(model_hash.delete(:additional_config))
          resolve_workflow_data(model_hash, workflow)
          build_workflow_event_associations(workflow, model_hash.delete(:events))
          build_subflow_def_associations(workflow, model_hash.delete(:subflow_defs))
          workflow.assign_attributes(model_hash)
          create_im_workflow(workflow, parent_workflow, selective_sync?)
        end

        def import_draft(model_hash, child_workflow, parent_workflow)
          return if model_hash.blank?
          child_workflow = scoper.new({name: model_hash[:name]})
          child_workflow.additional_config = transform_yaml_to_hash(model_hash.delete(:additional_config))
          resolve_workflow_data(model_hash, child_workflow)
          build_workflow_event_associations(child_workflow, model_hash.delete(:events))
          build_subflow_def_associations(child_workflow, model_hash.delete(:subflow_defs))
          child_workflow.assign_attributes(model_hash)
          child_workflow.parent_id = parent_workflow.id if parent_workflow.present?
          child_workflow.save!
        end

        def find_model_instance(model_class, config, workspace_id)
          Account.current.workflows.find_by(workspace_id: workspace_id, api_name: config.entity_api_name, module_id: Workflow::WF_MODULES_LIST[module_name.to_s])
        end

        def resolve_activation_deactivation_meta(model_hash, workflow)
          return unless model_hash[:activated_at] || model_hash[:deactivated_at]

          status = model_hash[:status]
          is_new_record = workflow.new_record?
          if !is_new_record && workflow.status == status
            # non status update case - retain the target data
            model_hash[:deactivated_at] = workflow.deactivated_at
            model_hash[:deactivated_by] = workflow.deactivated_by
            model_hash[:activated_at] = workflow.activated_at
            model_hash[:activated_by] = workflow.activated_by
            return
          end

          case status
          when Workflow::STATES[:active]
            model_hash[:activated_at] = Time.zone.now
            model_hash[:deactivated_at] = nil
            model_hash[:deactivated_by] = nil
            unless is_new_record
              model_hash[:deactivated_at] = workflow.deactivated_at
              model_hash[:deactivated_by] = workflow.deactivated_by
            end
            model_hash[:activated_by] = resolve(:UserConfiguration, model_hash[:activated_by], save_partially_completed: true) if model_hash[:activated_by].present?
          when Workflow::STATES[:inactive]
            model_hash[:deactivated_at] = Time.zone.now
            model_hash[:activated_at] = nil # case not possible - Inactive state with empty activated info is not possible. If inactive, activated will have entry
            model_hash[:activated_by] = nil
            unless is_new_record
              model_hash[:activated_at] = workflow.activated_at
              model_hash[:activated_by] = workflow.activated_by
            end
            model_hash[:deactivated_by] = resolve(:UserConfiguration, model_hash[:deactivated_by], save_partially_completed: true) if model_hash[:deactivated_by].present?
          else
            unless is_new_record
              model_hash[:deactivated_at] = workflow.deactivated_at
              model_hash[:deactivated_by] = workflow.deactivated_by
              model_hash[:activated_at] = workflow.activated_at
              model_hash[:activated_by] = workflow.activated_by
            else
              model_hash[:deactivated_at] = nil
              model_hash[:deactivated_by] = nil
              model_hash[:activated_at] = nil
              model_hash[:activated_by] = nil
            end
          end
        end

        def resolve_workflow_data(result_hash, workflow)
          self.node_context_data = {}
          resolve_subflow_defs(result_hash)
          resolve_events(result_hash)
          result_hash
        end

        def resolve_events(result_hash)
          events_hash = result_hash[:events]
          return result_hash if events_hash.blank?
          events_hash.each do |event_hash|
            resolve_event(event_hash)
            resolve_nodes(event_hash)
          end
        end

        def resolve_subflow_defs(result_hash)
          subflow_defs = result_hash[:subflow_defs]
          return result_hash if subflow_defs.blank?
          subflow_defs.each do |subflow_def_hash|
            loop_wf_name = result_hash[:name] || result_hash["name"]
            split_loop_wf_name = loop_wf_name.to_s.split('-')
            loop_wf_node = split_loop_wf_name[1]&.strip
            populate_loop_input_lookup(subflow_def_hash, loop_wf_node, loop_wf_name)
            populate_subflow_input_lookup(subflow_def_hash)
            resolve_nodes(subflow_def_hash)
            resolve_loop_data(subflow_def_hash)
            resolve_input_data(subflow_def_hash)
            resolve_output_data(subflow_def_hash)
          end
          result_hash
        end

        def populate_subflow_input_lookup(subflow_def_hash)
          return subflow_def_hash if subflow_def_hash.blank?
          wf_node = subflow_def_hash[:wf_node]
          return subflow_def_hash if wf_node.blank?
          node_context_data[wf_node.to_i] ||= {}
          input_data = subflow_def_hash[:input_data]
          return subflow_def_hash if input_data.blank?
          input_data.each do |input|
            next if input.blank?
            input_key = input.dig(:key)
            next if input_key.blank?
            fs_object = input.dig(:fs_object)
            node_context_data[wf_node.to_i][input_key] = fs_object
          end
          subflow_def_hash
        end

        def populate_loop_input_lookup(subflow_def_hash, wf_node, loop_wf_name)
          return subflow_def_hash if subflow_def_hash.blank? || wf_node.blank?
          node_context_data[wf_node.to_i] ||= {}
          loop_data = subflow_def_hash[:loop_data]
          return subflow_def_hash if loop_data.blank?
          loop_data_dup = loop_data.dup.with_indifferent_access
          set_loop_node_context_data(wf_node, loop_data_dup, loop_wf_name)
          subflow_def_hash
        end

        def set_loop_node_context_data(wf_node, loop_data_dup, loop_wf_name)
          if loop_data_dup[:parent_type].eql?('reader')
            set_reader_loop_context_data(wf_node, loop_wf_name)
          else
            set_standard_loop_context_data(wf_node, loop_data_dup)
          end
        end

        # Currently we are setting this data from redis as the loop block does not have the context data but the subflow def has
        # The loop name is used as the key since it is unique for each loop block and the iteration context cant be modified once created and any change on it will create a new workflow
        def set_reader_loop_context_data(wf_node, loop_wf_name)
          redis_key = "workflow_loop_context:#{loop_wf_name}"
          loop_context = BaseRedis.get_full_hash(redis_key) || {}
          node_context_data[wf_node.to_i] = {
            'loop_evaluate_on_co_type': loop_context['loop_evaluate_on_co_type'].presence,
            'loop_evaluate_on_co_id': loop_context['loop_evaluate_on_co_id'].presence
          }
        end

        # For all other iteratables other than reader, we are setting the context data based on the parent type and name
        def set_standard_loop_context_data(wf_node, loop_data)
          node_context_data[wf_node.to_i] = {
            'name' => "#{loop_data[:parent_type]}",
            'value' => "#{loop_data[:name]}"
          }
        end

        def resolve_loop_block_node(node_hash)
          workflow_hash = node_hash.dig(:loop_block, :loop_hash)
          workflow = scoper.new
          workflow.additional_config = transform_yaml_to_hash(workflow_hash.delete(:additional_config))
          resolve_workflow_data(workflow_hash, workflow)
          build_workflow_event_associations(workflow, workflow_hash.delete(:events))
          build_loop_subflow_def_associations(workflow, workflow_hash.delete(:subflow_defs))
          workflow_hash.delete(:child_workflow)
          workflow.assign_attributes(workflow_hash.except(:loop_block))
          loop_context_data << { workflow: workflow, wf_node: node_hash.dig(:loop_block, :wf_node) }
        end

        def resolve_input_data(subflow_def_hash)
          input_data = subflow_def_hash[:input_data]
          return subflow_def_hash if input_data.blank?
          input_data.each do |input|
            resolve_object_reference(input.dig(:fs_object), input.dig(:type))
          end
        end

        def resolve_output_data(subflow_def_hash)
          output_data = subflow_def_hash[:output_data]
          return subflow_def_hash if output_data.blank?
          output_data.each do |output|
            resolve_object_reference(output.dig(:fs_object), output.dig(:type))
            output[:value] = resolve_evaluate_on(output.dig(:value), output)
          end
        end

        def resolve_loop_data(subflow_def_hash)
          loop_data = subflow_def_hash[:loop_data]
          return subflow_def_hash if loop_data.blank?
          original_evaluate_on = evaluate_on
          case loop_data.dig(:parent_type)
          when 'sr_lookup_fields'
            resolve_sr_lookup_loop_data(loop_data)
          when 'requested_for_fields', 'requester_fields'
            self.evaluate_on = 'requester'
            resolve_standard_loop_data(loop_data)
            resolve_reader_nested_rules(loop_data)
          when 'ticket_fields', 'problem_fields', 'change_fields', 'release_fields'
            self.evaluate_on = loop_data[:parent_type].split('_')[0]
            resolve_standard_loop_data(loop_data)
            resolve_reader_nested_rules(loop_data)
          end
          loop_data[:condition] = resolve_condition_node(loop_data[:condition]) if loop_data[:condition].present?
          self.evaluate_on = original_evaluate_on
          loop_data
        end

        def resolve_sr_lookup_loop_data(loop_data)
          resolved_item_id = resolve(:CatalogItemConfiguration, loop_data[:item_id])
          loop_data[:item_id] = resolved_item_id if resolved_item_id.present?
          item = Account.current.catalog_items.find_by(id: loop_data[:item_id])
          return loop_data if item.blank?
          item_field = sr_field_by_api_name(item.flat_fields, loop_data[:name])
          return loop_data if item_field.blank?
          loop_data[:item_id] = item.id.to_s
          loop_data[:name] = item_field.name
          loop_data[:field_id] = item_field.id
          loop_data
        end

        def resolve_standard_loop_data(loop_data)
          field_type = loop_data[:lookup_type].present? ? :custom_lookup : nil
          loop_data[:name] = resolve_field_name(loop_data[:name], field_type)
          resolve_reader_nested_rules(loop_data)
        end

        def resolve_nodes(events_hash)
          nodes_hash = events_hash[:nodes]
          return events_hash if nodes_hash.blank?
          sort_workflow_nodes_by_priority(nodes_hash)
          nodes_hash.each do |node_hash|
            resolve_node(node_hash)
          end
        end

        # need to add changes for config item
        def resolve_field_name(field_name, field_type = :not_col_name)
          return field_name if field_name.blank?
          if field_name.is_a?(Array)
            field_name.map! { |val| resolve_field_from_api_name(val, field_type) }
          else
            field_name = resolve_field_from_api_name(field_name, field_type)
          end
          field_name
        end

        def customizable_default_field(field_name)
          return false if user_fields?
          return false unless module_name == :ticket || module_name == :change
          field = fields_list.detect { |field| field.is_default_field? && field.api_name.eql?(field_name) }
          return false unless field && %w(default_urgency default_impact default_priority default_risk).include?(field.field_type)
          field.respond_to?(:im_required) && field.im_required
        end

        # value transformation code starts here
        def resolve_value(field_value, field_name)
          if field_value.is_a?(Array)
            field_value.map! { |val| resolve_value_from_api_name(val, field_name, entity_field)&.to_s }
          elsif field_value.present?
            field_value = resolve_value_from_api_name(field_value, field_name, entity_field)&.to_s
          end
          field_value
        end

        def resolve_value_from_api_name(field_value, field_name, entity_field)
          return field_value if field_value.in?(DEFAULT_VALUE)
          case
          when ((field_name == :source || field_name == :sources) && !entity_field)
            resolve_source_value(field_value)
          when field_name == :status && !entity_field
            resolve_status_value(field_value)
          when field_name == :workspace_id && !entity_field
            resolved_value = with_error_handling(:workspace_not_present) { resolve(:WorkspaceConfiguration, field_value) }
            Account.current.workspaces_from_cache.detect { |ws| ws.id == resolved_value }&.display_id || resolved_value
          when field_name == :department_name && !entity_field
            resolved_value = resolve(:DepartmentConfiguration, field_value)
            resolved_value.is_a?(Integer) ? Account.current.departments.find_by(id: resolved_value)&.name : resolved_value
          when field_name == :department_id_value && !entity_field
            resolve(:DepartmentConfiguration, field_value)
          when field_name == :generate_document && !entity_field
            resolve(:CatalogItemConfiguration, field_value)
          when Va::Constants::WF_LOOKUP_CLASS_MAPPER.key?(field_name) && !entity_field
            resolve_lookup_value(field_name, field_value)
          when Va::Constants::WF_LOOKUP_CLASS_MAPPER.value?(field_name) && !entity_field
            lookup_value_by_class(field_name, field_value)
          when InstanceManagement::InternalInstanceConfig::Constants::REMOTE_FIELD_ENTITY_MAP[field_name.to_sym].present?
            resolve_remote_config(field_name, field_value)
          when fields_list.any? { |field| field.api_name.eql?(field_name.to_s) } && entity_field
            resolve_field_value(field_value, field_name)
          else
            if workspace_config_migration?
              field = fields_list.detect { |field| field.name.eql?(field_name.to_s) }
              return resolve_ticket_type_value(field, field_value) if field.respond_to?(:ticket_type_field?) && field.ticket_type_field?
            end
            field_value
          end
        end

        def resolve_field_value(field_value, field_name)
          field = fields_list.detect { |field| field.api_name.eql?(field_name.to_s) }
          return resolve_ticket_type_value(field, field_value) if field.respond_to?(:ticket_type_field?) && field.ticket_type_field?
          return field_value unless field && field.field_type.in?(Va::WfAutomationDefinition::CUSTOM_FIELD_FOR_COL_NAME)
          data_source = field_data_source(field)
          return resolve_value_from_api_name(field_value, data_source, false) if data_source.present?
          resoved_value = resolve(field_choice_module_type, field_value)
          (field.multi_select_field? && resoved_value.is_a?(Integer)) ? field.picklist_values.find(resoved_value).display_id : resoved_value
        end

        def resolve_lookup_value(field_name, field_value)
          class_name = Va::Constants::WF_LOOKUP_CLASS_MAPPER[field_name]
          lookup_value_by_class(class_name, field_value)
        end

        def resolve_ticket_type_value(field, field_value)
          return field_value unless workspace_config_migration?
          ticket_types = Workspace.current.ticket_types_from_cache.collect(&:value)
          field_value.in?(ticket_types) ? field_value : ticket_types.first
        end

        def lookup_value_by_class(class_name, field_value)
          return field_value if field_value.in?(GROUP_DEFAULT_VALUE) || field_value.blank?
          model_class = ActiveRecord::Base.const_get(class_name.to_s)
          resolve(model_class.new.safe_send(:configuration_name), field_value)
        end

        def build_workflow_event_associations(workflow, wf_events)
          wf_events.each do |event_attr|
            wf_event = workflow.events.find_or_initialize_by(wf_node: event_attr[:wf_node])
            event_attr.delete(:nodes).each do |node_attr|
              wf_node = wf_event.nodes.find_or_initialize_by(wf_node: node_attr[:wf_node])
              subflow_id = node_attr.delete(:subflow_id)
              wf_node.assign_attributes(node_attr.except(:loop_block))
              wf_node.build_node_mapping(subflow_id: subflow_id) if subflow_id.present? && wf_node.node_type(node_attr[:wf_node]) == :subflow
            end
            wf_event.flow = transform_yaml_to_hash(event_attr.delete(:flow))
            wf_event.assign_attributes(event_attr)
            wf_event.instance_variable_set(:@dont_audit_draft, true)
          end
          workflow
        end

        def build_loop_subflow_def_associations(workflow, sf_defs)
          sf_defs.each do |sf_attr|
            sf_event = workflow.subflow_defs.find_or_initialize_by(wf_node: sf_attr[:wf_node])
            sf_attr.delete(:nodes).each do |node_attr|
              wf_node = sf_event.nodes.find_or_initialize_by(wf_node: node_attr[:wf_node])
              subflow_id = node_attr.delete(:subflow_id)
              wf_node.build_node_mapping(subflow_id: subflow_id) if subflow_id.present? && wf_node.node_type(node_attr[:wf_node]) == :subflow
              wf_node.assign_attributes(node_attr.except(:loop_block))
            end
            sf_event.flow = transform_yaml_to_hash(sf_attr.delete(:flow))
            sf_event.assign_attributes(sf_attr)
            sf_event.instance_variable_set(:@dont_audit_draft, true)
          end
          workflow
        end

        def build_subflow_def_associations(workflow, sf_defs)
          sf_defs.each do |sf_attr|
            sf_event = workflow.subflow_defs.find_or_initialize_by(wf_node: sf_attr[:wf_node])
            sf_attr.delete(:nodes).each do |node_attr|
              wf_node = sf_event.nodes.find_or_initialize_by(wf_node: node_attr[:wf_node])
              wf_node.assign_attributes(node_attr)
            end
            sf_event.flow = transform_yaml_to_hash(sf_attr.delete(:flow))
            sf_event.assign_attributes(sf_attr)
            sf_event.instance_variable_set(:@dont_audit_draft, true)
          end
          workflow
        end

        def transform_yaml_to_hash(yaml_data)
          return yaml_data if yaml_data.blank?
          YAML.safe_send(:load, yaml_data)
        end

        def field_data_source(field)
          LookupFields::Constants::DATA_SOURCE_CLASSES[field.data_source]&.to_sym
        end

        # overridden
        def field_column_name(field)
          field.prefered_col_name
        end

        # overridden
        def resolve_source_value(field_value)
          Account.current.ticket_sources_from_cache.detect { |source| source.api_name.eql?(field_value.to_s) }&.choice_id || field_value
        end

        # overridden
        def resolve_status_value(field_value)
          Account.current.ticket_statuses.detect { |status| status.api_name.eql?(field_value.to_s) }&.status_id || field_value
        end

        def fields_list
          user_fields? ? Account.current.contact_form.contact_fields_from_cache : evaluate_on_loop_context.present? ? loop_fields_list : module_fields_list
        end

        def user_fields?
          evaluate_on.present? && (evaluate_on.eql?('requested_for') || evaluate_on.eql?('requester'))
        end

        # overridden
        def custom_field_module_type
          fields_list.first.safe_send(:configuration_name)
        end

        def construct_hyperlink(model)
          "/ws/#{model.workspace_id}/admin/#{module_name}_automators/#{model.id}"
        end

        def fallback_url(workspace_id)
          "/ws/#{workspace_id}/admin/automators"
        end

        def sr_field_by_api_name(fields, field_name)
          field_id = resolve(:CatalogItemFormFieldConfiguration, field_name)
          if field_id.present?
            fields.find { |field| field.safe_send(:id).eql?(field_id) }
          else
            fields.find { |field| field.safe_send(:entity_api_name).eql?(field_name) }
          end
        end

        def resolve_reader_nested_rules(filter)
          return filter if filter[:nested_rules].blank?
          filter[:nested_rules].each do |nested_rule|
            nested_rule[:name] = nested_rule[:column_name] = resolve_field_name(nested_rule[:name])
          end
        end

        # overridden
        def workflow_type
        end
      end
    end
  end
end
