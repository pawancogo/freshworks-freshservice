# frozen_string_literal: true
# rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Metrics/MethodLength, Metrics/AbcSize, Cop/CopDisableFinder
module InstanceManagement
  module Modules
    module Concerns
      module WorkflowNodeImportConcern
        extend ActiveSupport::Concern
        include Workflow::NodeLimitHelper
        include WorkflowNodes::Action::SendApprovalMail::SandboxUtil
        include ::Itil::BusinessObject::Helpers

        SUPPORTED_CUSTOM_FIELDS = %w(custom_text custom_paragraph custom_checkbox custom_number custom_multi_select_dropdown custom_dropdown custom_date custom_decimal custom_lookup custom_multi_lookup nested_field custom_phone_number custom_url)
        DEFAULT_FIELD = %w(wf_reporting_manager reporting_manager_id associated_asset_ids)
        SKIP_RESOLVE_FIELD_NAME = %w(id)
        MODULE_FIELD_TYPES = %w(ticket_fields problem_fields change_fields release_fields).freeze
        CONFIG_ITEMS = 'config_items'
        SR_LOOKUP_FIELDS = 'sr_lookup_fields'

        def resolve_node(node_hash)
          return node_hash if node_hash[:data].blank?
          node_type = node_type(node_hash[:wf_node]).to_sym
          if node_type.eql?(:condition)
            resolve_condition_node(node_hash)
          elsif node_type.eql?(:webrequest)
            resolve_credential_id(node_hash)
          elsif node_type.eql?(:timer)
            resolve_business_hours_id(node_hash)
          elsif node_type.eql?(:reader)
            resolve_reader_node(node_hash)
          elsif node_type.eql?(:subflow)
            resolve_subflow_node(node_hash)
          elsif node_type.eql?(:loop_block)
            resolve_loop_block_node(node_hash)
          else
            resolve_action_node(node_hash)
          end
        end

        def resolve_action_node(node_hash)
          node_data = node_hash.dig(:data, :actions)
          return node_hash if node_data.blank?

          self.evaluate_on = node_hash.dig(:data, :target)
          resolve_node_data(node_data)
          node_hash
        end

        def resolve_condition_node(node_hash)
          node_data = node_hash.dig(:data, :any) || node_hash.dig(:data, :all)
          return node_hash if node_data.blank?

          resolve_node_data(node_data, :condition)
          node_hash
        end

        def resolve_node_data(node_data, node_type = :action, nested_field = false)
          t = %w(set_requester set_request_for)
          orginal_evaluate_on = evaluate_on
          node_data.map! do |n_data|
            if node_type == :action
              action_name = n_data[:name]
              if action_name == 'add_a_cc'
                next resolve_add_a_cc(n_data)
              elsif t.include?(action_name)
                next resolve_set_requester(n_data)
              end
            end
            if loop_block_condition?(n_data)
              original_name = n_data[:name]
              current_node_context = node_context_data[n_data[:evaluate_on].to_i]
              n_data[:name] = current_node_context['value'] if current_node_context.present? && (module_field_type?(current_node_context['name']) || current_node_context['name'].eql?(SR_LOOKUP_FIELDS))
              n_data[:name] = 'associated_asset_ids' if current_node_context.present? && current_node_context['value'].to_s.eql?(CONFIG_ITEMS)
              resolve_loop_filter_evaluate_on(n_data, node_type) if %w(loop_block).include?(n_data[:parent_type])
              resolve_sr_field_refs(n_data) if current_node_context['name'].eql?(SR_LOOKUP_FIELDS)
              self.evaluate_on_loop_context = evaluate_on
            end
            self.entity_field = (n_data[:field_type].present? && SUPPORTED_CUSTOM_FIELDS.include?(n_data[:field_type])) || n_data[:date_field] || nested_field || (n_data[:field_type].eql?('default_category') && node_type.eql?(:condition)) || customizable_default_field(n_data[:name])
            method_name = "resolve_#{n_data[:name]}"
            self.evaluate_on = n_data[:evaluate_on] if node_type.eql?(:condition) && !nested_field
            send(method_name, n_data) if !entity_field && respond_to?(method_name)
            n_data = resolve_node_value(n_data, node_type)
            resolve_lookup_data(n_data)
            resolve_sr_fields(n_data)
            n_data[:name] = resolve_field_name(n_data[:name], n_data[:field_type])&.to_s unless (current_node_context.present? && current_node_context['name'].eql?(SR_LOOKUP_FIELDS)) || (node_type.eql?(:condition) && (n_data[:parent_type].eql?('reader') || loop_reader_condition?(n_data))) || ([:action, :condition].include?(node_type) && n_data[:field_type].in?(%w[default_category nested_field]) && n_data[:parent_type].in?(%w(input output subflow))) || !entity_field
            alter_field_name(n_data, node_type) unless %w(input output subflow).include?(n_data[:parent_type]) && %w(action condition).include?(node_type.to_s) && n_data[:field_type].in?(%w[default_category nested_field])
            n_data[:readers].map! do |r_data|
              r_data.stringify_keys!
            end if node_type.eql?(:action) && n_data[:readers].present?
            self.entity_field = nil
            n_data[:name] = original_name if current_node_context.present? && (module_field_type?(current_node_context["name"]) || current_node_context['value'].to_s.eql?(CONFIG_ITEMS) || current_node_context['name'].eql?(SR_LOOKUP_FIELDS))
            n_data
          end
          self.evaluate_on = orginal_evaluate_on
        end

        def loop_reader_condition?(n_data)
          n_data[:parent_type] == 'loop_block' && node_context_data.present? && node_context_data[n_data[:evaluate_on].to_i].present? && node_context_data[n_data[:evaluate_on].to_i][:loop_evaluate_on_co_type].present?
        end

        def loop_block_condition?(n_data)
          n_data[:parent_type] == 'loop_block' && node_context_data.present? && node_context_data[n_data[:evaluate_on].to_i].present? && (module_field_type?(node_context_data[n_data[:evaluate_on].to_i]["name"]) || %w(ticket problem change release).include?(node_context_data[n_data[:evaluate_on].to_i]["name"]) || node_context_data[n_data[:evaluate_on].to_i]["name"].eql?(SR_LOOKUP_FIELDS))
        end

        def module_field_type?(field_name)
          MODULE_FIELD_TYPES.include?(field_name)
        end

        def resolve_loop_filter_evaluate_on(n_data, node_type)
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
            resolve_associated_entity_fields_evaluate_on(object_name, object_value)
          when 'task_fields', *MODULE_FIELD_TYPES
            self.evaluate_on = object_name.split('_')[0]
          end
          n_data
        end

        def resolve_associated_entity_fields_evaluate_on(object_name, object_value)
          case object_value
          when 'tickets', 'minor_tickets', 'successor_tickets', 'tickets_caused', 'config_items'
            self.evaluate_on = 'ticket'
          when 'itil_changes', 'itil_change_causes'
            self.evaluate_on = 'change'
          when 'itil_problems'
            self.evaluate_on = 'problem'
          end
        end

        def resolve_node_value(n_data, node_type)
          return n_data if unresolvable_node_data?(n_data, node_type)
          orginal_evaluate_on = evaluate_on
          if %w(input output subflow).include?(n_data[:parent_type]) && node_type.eql?(:condition)
            n_data = resolve_sf_filter(n_data, node_type)
          elsif %w(input output subflow).include?(n_data[:parent_type]) && node_type.eql?(:action)
            n_data = resolve_sf_action(n_data, node_type)
          elsif (n_data[:parent_type].eql?('reader') || loop_reader_condition?(n_data)) && node_type.eql?(:condition)
            n_data = resolve_bo_filter(n_data, node_type)
          elsif n_data[:name].eql?('hardware::product') || (n_data[:multilevel_label].present? && n_data[:multilevel_label].eql?('Asset Fields.Product'))
            n_data[:value] = resolve_value_for_asset(n_data[:value], :product)
          elsif n_data[:name].eql?('hardware::vendor') || (n_data[:multilevel_label].present? && n_data[:multilevel_label].eql?('Asset Fields.Vendor'))
            n_data[:value] = resolve_value_for_asset(n_data[:value], :vendor)
          # RHS action
          elsif n_data[:multilevel_label].present? && node_type.eql?(:action)
            self.evaluate_on = n_data[:parent_value] if n_data[:parent_value].in?(Va::WfAutomationDefinition::PERMITTED_EVALUATE_ON)
            n_data[:value] = resolve_field_name(n_data[:value], n_data[:field_type])
          # RHS condition
          elsif n_data[:rhs_multilevel_label].present? && node_type.eql?(:condition)
            self.evaluate_on = n_data[:rhs_parent_value] if n_data[:rhs_parent_value].in?(Va::WfAutomationDefinition::PERMITTED_EVALUATE_ON)
            n_data[:value] = resolve_field_name(n_data[:value], n_data[:field_type])
          elsif n_data[:value].present?
            n_data[:value] = resolve_value(n_data[:value], n_data[:name].to_sym)
          end
          self.evaluate_on = orginal_evaluate_on
          n_data
        end

        def resolve_bo_filter(n_data, node_type)
          retries = 0
          begin
            n_data = ::Itil::BusinessObject::ImLegoFieldsHelper.resolve_filter_value(n_data.stringify_keys, self)
            n_data.delete(:resolver_meta)
            n_data.delete(:name_module_type)
            n_data.delete(:name_api_name)
          rescue => e
            retries += 1
            raise e if retries >= 3
            retry
          end
          n_data
        end

        def fetch_object_type(n_data, node_type)
          return nil if n_data.blank? || n_data[:name].blank?
          key_name = n_data[:name]
          reader_node_id = node_type.eql?(:condition) ? n_data[:evaluate_on] : n_data[:parent_value]
          return nil if reader_node_id.blank?
          context_data = node_context_data&.dig(reader_node_id.to_i)
          return nil if context_data.blank?
          key_parts = key_name.to_s.split(".")
          return nil if key_parts.empty?
          context_data[key_parts.first]
        end

        def resolve_sf_filter(n_data, node_type)
          return n_data if n_data.blank?
          object_type = fetch_object_type(n_data, node_type)
          return n_data if object_type.blank?
          object_name = object_type[:name] || object_type['name']
          object_value = object_type[:value] || object_type['value']
          return n_data if object_name.blank?
          case object_name
          when 'custom_objects'
            resolve_custom_objects_import(n_data)
          when 'task_fields'
            original_evaluate_on = evaluate_on
            self.evaluate_on = 'task'
            resolve_tcpr_fields_import(n_data, object_value)
            self.evaluate_on = original_evaluate_on
          when *MODULE_FIELD_TYPES
            original_evaluate_on = evaluate_on
            self.evaluate_on = object_name.split('_')[0]
            resolve_tcpr_fields_import(n_data, object_value)
            self.evaluate_on = original_evaluate_on
          else
            resolve_other_object_types_import(n_data, object_name)
          end
          n_data
        end

        def resolve_sf_action(n_data, node_type)
          return n_data if n_data.blank? || n_data[:value].blank? || n_data[:rule_type] != 'nested_rule'
          field_name_with_key = n_data[:value]
          key_parts = field_name_with_key.to_s.split('.')
          return if key_parts.length < 2
          key = key_parts.first
          field_name = key_parts[1]
          resolved_name = resolve_field_name(field_name)
          n_data[:name] = 'set_nested_fields'
          n_data[:category_name] = resolved_name
          n_data[:value] = "#{key}.#{resolved_name}"
          # Handle nested rules safely
          if n_data[:nested_rules].is_a?(Array)
            n_data[:nested_rules].each do |nested_rule|
              next if nested_rule.blank? || nested_rule[:name].blank?
              nested_rule[:name] = resolve_field_name(nested_rule[:name])
            end
          end
          n_data
        end

        def resolve_tcpr_fields_import(n_data, object_value)
          if n_data[:rule_type].present?
            resolve_tcpr_nested_fields_import(n_data)
          else
            resolve_tcpr_dd_fields_import(n_data, object_value)
          end
        end

        def resolve_tcpr_nested_fields_import(n_data)
          return if n_data[:name].blank?
          field_name_with_key = n_data[:name]
          key_parts = field_name_with_key.to_s.split('.')
          return if key_parts.length < 2
          key = key_parts.first
          field_name = key_parts[1]
          resolved_name = resolve_field_name(field_name)
          n_data[:name] = "#{key}.#{resolved_name}"
          n_data[:value] = safe_resolve_value_import(n_data[:value], resolved_name.to_sym)
          # Handle nested rules safely
          return unless n_data[:nested_rules].is_a?(Array)
          n_data[:nested_rules].each do |nested_rule|
            next if nested_rule.blank? || nested_rule[:name].blank?
            nested_field_parts = nested_rule[:name].to_s.split('.')
            next if nested_field_parts.length < 2
            nested_key = nested_field_parts.first
            nested_field_name = nested_field_parts[1]
            nested_resolved_name = resolve_field_name(nested_field_name)
            nested_rule[:name] = "#{nested_key}.#{nested_resolved_name}"
            nested_rule[:value] = safe_resolve_value_import(nested_rule[:value], nested_resolved_name.to_sym)
          end
        end

        def resolve_tcpr_dd_fields_import(n_data, object_value)
          return if object_value.blank?
          if n_data[:value].is_a?(Array)
            n_data[:value] = n_data[:value].filter_map do |value|
              safe_resolve_value_import(value, object_value.to_sym)
            end
          else
            n_data[:value] = safe_resolve_value_import(n_data[:value], object_value.to_sym)
          end
        end

        def resolve_custom_objects_import(n_data)
          return if n_data[:bo_id].blank?
          resolved_bo_id = safe_resolve_import(:'BusinessObjectConfiguration', n_data[:bo_id])
          n_data[:bo_id] = resolved_bo_id.to_s if resolved_bo_id.present?
        end

        def resolve_other_object_types_import(n_data, object_name)
          return if object_name.blank?
          if n_data[:value].is_a?(Array)
            n_data[:value] = n_data[:value].filter_map do |value|
              safe_resolve_objects_value_by_type_import(object_name, value)
            end
          else
            n_data[:value] = safe_resolve_objects_value_by_type_import(object_name, n_data[:value])
          end
        end

        def safe_resolve_value_import(value, field_type)
          return value if value.blank?
          resolve_value(value, field_type)
        end

        def safe_resolve_import(dependency_type, value)
          return value if value.blank?
          resolve(dependency_type, value)
        end

        def safe_resolve_objects_value_by_type_import(object_name, value)
          return value if value.blank?
          resolve_objects_value_by_type(object_name, value).to_s
        end

        def unresolvable_node_data?(n_data, node_type)
          n_data[:name]&.to_sym.in?(%i(send_approval_mail add_watcher)) ||
          (node_type.eql?(:condition) && %w(reader input output subflow).include?(n_data[:rhs_parent_type])) ||
          (node_type.eql?(:action) && (%w(reader).include?(n_data[:parent_type])) || n_data[:sr_lookup_fields].present? )
        end

        def alter_field_name(n_data, node_type)
          return resolve_nested_fields(n_data, node_type) if n_data[:field_type].in?(%w[default_category nested_field])
          return n_data if n_data[:setter].blank?
          if n_data[:setter].eql?('remove_from_ms')
            n_data[:name] = "remove___#{n_data[:name]}"
          elsif n_data[:setter].eql?('add_to_ms')
            n_data[:name] = "append___#{n_data[:name]}"
          end
          n_data
        end

        def resolve_nested_fields(n_data, node_type)
          n_data[:category_name] = resolve_field_name(n_data[:category_name], n_data[:field_type]) if n_data[:category_name].present?
          resolve_node_data(n_data[:nested_rules], node_type, n_data[:field_type].eql?('nested_field'))
        end

        def resolve_lookup_data(n_data)
          return n_data if n_data[:lookup_data].blank?
          n_data[:lookup_data] = resolve_field_name(n_data[:lookup_data])
          n_data
        end

        def resolve_add_task(n_data)
          n_data[:assign_to] = resolve_value(n_data[:assign_to], :user_id)
          n_data[:workspace_id] = resolve_value(n_data[:workspace_id], :workspace_id) if n_data.key?(:workspace_id)
          n_data[:group_belongs] = resolve_value(n_data[:group_belongs], :group_id)
          n_data[:custom_field] = resolve_task_custom_fields(n_data[:custom_field]) if n_data.key?(:custom_field)
        end

        def resolve_add_a_cc(n_data)
          n_data = resolve_lookup_data(n_data) if n_data[:lookup_data].present?
          n_data = resolve_sr_fields_email(n_data, :sr_lookup_fields) if n_data[:sr_lookup_fields].present?
          n_data[:readers]&.map!(&:stringify_keys!)
          n_data[:rg_list] = resolve_value(n_data[:rg_list], :requester_group_id) if n_data[:rg_list].present?
          n_data[:ag_list] = resolve_value(n_data[:ag_list], :group_id) if n_data[:ag_list].present?
          n_data[:value] = resolve_value(n_data[:value], n_data[:name].to_sym) if n_data[:value].present?
          n_data
        end

        def resolve_set_requester(action)
          ut = InstanceManagement::Utils
          ek = InstanceManagement::Exceptions::MissingDependencyException
          wan = Workspace.current.api_name
          case
          when action[:readers].present?
            action[:readers].map!(&:stringify_keys!)

          when action[:lookup_data].present?
            an, r = ut.test_resolve_static_field(action[:lookup_data].shift)
            fv = an
            unless r
              e = ek.new('Missing Configuration', wan, custom_field_module_type, an)

              f = module_fields_list.detect { |f| f.api_name == an }
              f || (selective_sync? && raise(e))
              f && (fv = f.name)
            end

            action[:lookup_data].unshift(fv)

          when action[:sr_lookup_fields].present?
            k = action[:sr_lookup_fields].keys.first
            iw, ri = ut.test_resolve_static_field(k)
            fan, rf = ut.test_resolve_static_field(action[:value])

            fv = fan
            iv = iw
            unless ri
              ian, iwan = ut.item_and_ws_api_names_by_key(iw)
              e = ek.new('Missing Configuration', wan, :CatalogItemConfiguration, ian)

              i, _ = cat_item_by_api_names(ian, iwan)
              if i
                iv = i.id.to_s
                unless rf
                  ee = ek.new('Missing Configuration', wan, :CatalogItemFormFieldConfiguration, fan)

                  f = i.flat_fields.detect { |f| f.entity_api_name == fan }
                  f || (selective_sync? && raise(ee))
                  f && (fv = f.name)
                end
              else
                selective_sync? && raise(e)
                iv = ian
              end
            end

            action[:value] = fv
            item_data = action[:sr_lookup_fields].delete(k)
            item_data && item_data.map!(&:stringify_keys!)
            item_data.try(:dig, 0).try(:key?, 'value') && (item_data[0]['value'] = fv)
            action[:sr_lookup_fields][iv] = item_data

          when action.key?(:direct_user)
            action.delete(:direct_user)
            uan, r = ut.test_resolve_static_field(action[:value])

            uv = uan
            unless r
              e = ek.new('Missing Configuration', wan, :UserConfiguration, uan)

              su = Account.current.system_user_from_cache
              u = (uan == su.try(:api_name).to_s) ? su : Account.current.users.find_by(api_name: uan)
              u || (selective_sync? && raise(e))
              u && (uv = u.id.to_s)
            end

            action[:value] = uv
          end

          action
        end

        def resolve_add_watcher(n_data)
          sr_lookup_fields = n_data[:sr_lookup_fields] || {}

          sr_fields = []
          sr_lookup_fields.values.each do |sr_item_data|
            sr_item_data.each do |field_data|
              sr_fields << field_data[:value]
            end
          end

          if n_data[:value].is_a?(Array)
            n_data[:value].map! do |user_api_name|
              resolve_add_watcher_value(user_api_name, sr_fields)
            end
          elsif n_data.key?(:value)
            n_data[:value] = resolve_add_watcher_value(n_data[:value], sr_fields)
          end
          n_data
        end

        def resolve_add_watcher_value(value, sr_fields)
          return value if value.blank?
          (value.in?(sr_fields) || value.in?(InstanceManagement::Modules::Concerns::WorkflowImportConcern::GROUP_DEFAULT_VALUE)) ? value : resolve(:UserConfiguration, value).to_s
        end

        def resolve_send_email_to_requester(n_data)
          n_data[:email_from] = resolve_value(n_data[:email_from], :user_id) if n_data.key?(:email_from)
        end

        def resolve_approval_with_sr_fields(n_data)
          sr_lookup_fields = n_data[:sr_lookup_fields] || {}

          sr_fields = []
          sr_lookup_fields.each do |_item, field_info|
            field_info.each do |field_data|
              sr_fields << (field_data['value'] || field_data[:value])
            end
          end

          if n_data[:value].is_a?(Array)
            n_data[:value].map! do |user_api_name|
              resolve_approval_value(user_api_name, sr_fields)
            end
          else
            n_data[:value] = resolve_approval_value(n_data[:value], sr_fields)
          end
          n_data
        end

        def resolve_approval_value(value, sr_fields)
          return value if value.blank?
          (value.in?(sr_fields) || value.in?(InstanceManagement::Modules::Concerns::WorkflowImportConcern::GROUP_DEFAULT_VALUE)) ? value : resolve(:UserConfiguration, value).to_s
        end

        def resolve_send_approval_mail(n_data)
          if n_data.key?(:meta)
            n_data = resolve_send_approval_mail_v2(n_data.deep_symbolize_keys!)
          else
            if n_data[:value].is_a?(Hash)
              n_data[:value]['user_data'] = resolve_value(n_data[:value].delete(:user_data), :user_id) if n_data.dig(:value, :user_data).present?
              n_data[:value]['cab_agents'] = resolve_value(n_data[:value].delete(:cab_agents), :user_id) if n_data.dig(:value, :cab_agents).present?
              n_data[:value]['cab_data'] = resolve_value(n_data[:value].delete(:cab_data), :cab_group_id) if n_data.dig(:value, :cab_data).present?
              resolve_change_approval_mail(n_data) if evaluate_on.eql?('change')
            else
              if n_data[:sr_lookup_fields].blank?
                n_data[:value] = resolve_value(n_data[:value], n_data[:name].to_sym)
              else
                resolve_approval_with_sr_fields(n_data)
              end
            end
          end
          n_data
        end

        def resolve_change_approval_mail(n_data)
          # Tranform old format data, for sample workflow please check in fixture with name CAB Approval for Major change requests
          if n_data[:value].is_a?(Hash) && n_data[:value][:cab_old_format].present?
            n_data_value_transformed = {}
            user_ids = []
            n_data[:value].delete(:cab_old_format)
            n_data[:value].each do |group_id, group_members|
              user_ids << group_members
              n_data_value_transformed[resolve_value(group_id, :cab_group_id)] = resolve_value(group_members, :user_id)
            end
            n_data[:value] = n_data_value_transformed
          end
          n_data[:value].stringify_keys!
          n_data
        end

        def resolve_send_email_to(n_data)
          n_data[:email_from] = resolve_value(n_data[:email_from], :user_id) if n_data.key?(:email_from)
          Workflow::BaseSendEmailTransformer.email_options.each do |type|
            next if n_data[type].blank?
            n_data[type][:user] = resolve_value(n_data[type][:user], :user_id)
            n_data[type][:rg_list] = resolve_value(n_data[type][:rg_list], :requester_group_id)
            n_data[type][:ag_list] = resolve_value(n_data[type][:ag_list], :group_id)
            n_data[type][:cab] = resolve_value(n_data[type][:cab], :cab_group_id) if n_data[type].key?(:cab)
            n_data[type][:lookup_data] = resolve_field_name(n_data[type][:lookup_data])
            resolve_sr_fields_email(n_data[type], :sr_lookup_fields) if n_data[type][:sr_lookup_fields].present?
            n_data[type].stringify_keys!
          end
          n_data
        end

        def resolve_send_email_to_agent(n_data)
          n_data[:email_from] = resolve_value(n_data[:email_from], :user_id) if n_data.key?(:email_from)
          n_data[:email_to] = resolve_value(n_data[:email_to], :user_id) if n_data[:email_to].present?
        end
        alias :send_email_to_requester :resolve_send_email_to_agent

        def resolve_send_email_to_group(n_data)
          n_data[:email_from] = resolve_value(n_data[:email_from], :user_id) if n_data.key?(:email_from)
          n_data[:email_to] = resolve_value(n_data[:email_to], :group_id)
        end

        def resolve_created_at(n_data)
          n_data[:business_hours_id] = resolve(:BusinessCalendarConfiguration, n_data[:business_hours_id][:bh_api_name], workspace_api_name: n_data[:business_hours_id][:ws_api_name])
        end

        def resolve_subflow_node(node_hash)
          subflow_hash = node_hash.delete(:subflow)
          return node_hash if subflow_hash.blank?
          subflow_api_name = subflow_hash.dig(:api_name)
          configuration_name = subflow_hash[:configuration_name]
          return node_hash if configuration_name.blank?
          node_hash[:subflow_id] = resolve(configuration_name.to_sym, subflow_api_name)
          subflow = Workspace.current.workflows.find_by(id: node_hash[:subflow_id])
          return node_hash if subflow.blank?
          populate_subflow_output_lookup(node_hash, subflow)
          resolve_mapping_data(node_hash)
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

        def resolve_mapping_data(node_hash)
          mapping_data = node_hash.dig(:data, :mappings)
          return node_hash if mapping_data.blank?
          mapping_data.each do |mapping|
            resolve_object_reference(mapping.dig(:fs_object), mapping.dig(:type))
            mapping[:value] = resolve_evaluate_on(mapping.dig(:value), mapping)
          end
        end

        def resolve_reader_node(node_hash)
          bo_api_name = node_hash.dig(:data, :bo_api_name)
          evaluate_type = node_hash.dig(:data, :evaluate_type)
          if evaluate_type.eql?('custom_objects')
            node_hash[:data][:evaluate_on] = resolve(:'BusinessObjectConfiguration', bo_api_name)
            filters = node_hash.dig(:data, :any) || node_hash.dig(:data, :all)
            filters.map! do |filter|
              orginal_evaluate_on = evaluate_on
              self.evaluate_on = 'requester' if filter[:parent_value].eql?('requested_for_fields') || filter[:parent_value].eql?('requester_fields')
              self.evaluate_on = filter[:parent_value].split('_')[0] if filter[:parent_value].in?(%w(ticket_fields problem_fields change_fields release_fields))
              field = fields_list.detect { |field| field.api_name == filter[:value] }
              self.entity_field = field.present? && !(field.class.to_s.in?(%w(Cmdb::NestedField Itil::ItTaskFormField ContactField)) ? field.default_field? : field.is_default_field? )
              self.evaluate_on = orginal_evaluate_on
              filter = resolve_reader_filter(filter)
              self.entity_field = nil
              filter
            end
          elsif itam_reader_sources.include?(evaluate_type)
            resolve_itam_fields(node_hash)
          end
          node_hash[:data].delete(:bo_api_name)
          node_hash
        end

        def resolve_itam_fields(node_hash) # Handles both native itam and advanced itam reader fields
          filters = node_hash.dig(:data, :any) || node_hash.dig(:data, :all)
          filters.map! do |filter|
            resolve_asset_filter(filter)
          end
          node_hash
        end

        def resolve_asset_filter(filter)
          return filter if %w(reader input output subflow).include?(filter.dig(:parent_value))
          orginal_evaluate_on = evaluate_on
          if filter[:parent_value].eql?('service_request_fields')
            filter = resolve_reader_sr_placeholder(filter)
          elsif filter.key?(:parent_value) && 'reader'.eql?(filter[:parent_type])
            filter.stringify_keys!
          elsif filter.key?(:parent_value)
            self.evaluate_on = 'requester' if filter[:parent_value].eql?('requested_for_fields') || filter[:parent_value].eql?('requester_fields')
            field_type = :custom_lookup if filter[:lookup_type].present?
            filter[:value] = resolve_field_name(filter[:value], field_type)
            resolve_reader_nested_rules(filter)
          else
            filter[:value] = resolve_value(filter[:value], filter[:name].to_sym)
          end
          self.evaluate_on = orginal_evaluate_on
          filter
        end

        # node_hash = {:"Ticket Task Form::cf_new_number_1"=>"", :"Ticket Task Form::cf_check11"=>"first_choice", :"Ticket Task Form::cf_check12"=>"testiing", :"ticket_task_form::cf_dp_task__1"=>"choice"}
        def resolve_task_custom_fields(node_hash = {})
          task_form_mod = module_name.to_s.include?('task') ? parent_entity : module_name
          task_custom_fields_hash = Task::TaskFormHelper.task_form_fields(Account.current, task_form_mod).each_with_object({}) { |field, hash| hash[field.api_name] = field if field.custom }.with_indifferent_access
          node_hash.each_with_object({}) do |(field_api_name, field_value), hash|
            field = task_custom_fields_hash[field_api_name]
            raise InstanceManagement::Exceptions::MissingDependencyException.new("Task field not found in target account : #{field_api_name}") if field.blank?
            hash[field.name] = field.field_type.eql?(:custom_dropdown) ? (field.choices.find { |choice| choice.api_name.eql?(field_value) }&.id || field_value) : field_value
          end.deep_symbolize_keys!
        end

        def resolve_reader_filter(filter)
          return filter if filter.dig(:parent_value).eql?('reader')
          orginal_evaluate_on = evaluate_on
          if filter[:parent_value].eql?('service_request_fields')
            filter = resolve_reader_sr_placeholder(filter)
          elsif filter.key?(:parent_value) && 'reader'.eql?(filter[:parent_type])
            filter
          elsif filter.key?(:parent_value) && !%w(input output subflow).include?(filter.dig(:parent_type))
            self.evaluate_on = 'requester' if filter[:parent_value].eql?('requested_for_fields') || filter[:parent_value].eql?('requester_fields')
            self.evaluate_on = filter[:parent_value].split('_')[0] if filter[:parent_value].in?(%w(ticket_fields problem_fields change_fields release_fields))
            field_type = :custom_lookup if filter[:lookup_type].present?
            filter[:value] = resolve_field_name(filter[:value], field_type)
            resolve_reader_nested_rules(filter)
          else
            filter = ::Itil::BusinessObject::ImLegoFieldsHelper.resolve_filter_value(filter.stringify_keys, self).deep_symbolize_keys
            filter.delete(:resolver_meta)
            filter.delete(:name_module_type)
            filter.delete(:name_api_name)
          end
          self.evaluate_on = orginal_evaluate_on
          filter
        end

        def resolve_reader_nested_rules(filter)
          Rails.logger.info "filter:: #{filter.inspect}"
          return filter if filter[:nested_rules].blank?
          filter[:nested_rules].each do |nested_rule|
            Rails.logger.info "field_module_type:: #{custom_field_module_type}, nested_rule: #{nested_rule.inspect}"
            nested_rule[:name] = nested_rule[:column_name] = resolve_field_name(nested_rule[:name])
          end
        end

        # FR Ticket ID: FS-208936
        def clean_filter_and_return(filter)
          filter.delete(:resolver_meta)
          filter
        end

        def resolve_reader_sr_placeholder(filter)
          resolved_item_id = resolve(:CatalogItemConfiguration, filter[:item_id])
          # If resolved_item_id is nil, we don't want to add it to the filter
          filter[:item_id] = resolved_item_id if resolved_item_id.present?
          item = Account.current.catalog_items.find_by(id: filter[:item_id])

          return clean_filter_and_return(filter) if item.blank?
          item_field = sr_field_by_api_name(item.flat_fields, filter[:value])
          return clean_filter_and_return(filter) if item_field.blank?

          filter = ::Itil::BusinessObject::ImLegoFieldsHelper.resolve_nested_fields(filter.stringify_keys, { catalog_mod_name: true }, item, [])
          filter[:item_id] = item.id.to_s
          filter[:value] = item_field.name
          filter[:field_id] = item_field.id
          filter.delete(:resolver_meta)
          filter.delete(:name_module_type)
          filter.delete(:name_api_name)
          filter
        end

        def resolve_credential_id(cred_hash)
          credential_id = cred_hash.dig(:data, :credential_id)
          return cred_hash if credential_id.blank?
          cred_hash[:data][:credential_id] = resolve(:ItilCredentialConfiguration, credential_id)
          cred_hash
        end

        def resolve_trigger_webhook(n_data)
          return n_data if n_data[:credential_id].blank?
          credential_id = resolve(:ItilCredentialConfiguration, n_data[:credential_id])
          cred = Account.current.itil_credentials.find_by(id: credential_id)
          n_data[:credential_id] = cred&.id
          n_data[:credential_display_name] = cred&.name
          n_data
        end

        def resolve_business_hours_id(timer_hash)
          timer_hash[:data][:based_on].stringify_keys!
          bh_config = timer_hash.dig(:data, :based_on, 'type_id')
          return timer_hash if bh_config.blank?
          timer_hash[:data][:based_on]['type_id'] = resolve(:BusinessCalendarConfiguration, bh_config[:bh_api_name], workspace_api_name: bh_config[:ws_api_name])&.to_s
          timer_hash
        end

        def resolve_sr_fields_email(n_data, n_data_key)
          resolve_catalog_items_data(n_data, n_data_key) do |_item_id, item_field_data, fields|
            item_field_data.each do |item_field|
              field = sr_field_by_api_name(fields, item_field[:value])

              next if field.blank?
              item_field.stringify_keys!
              item_field['value'] = field.name
            end
          end
        end

        def resolve_sr_fields(n_data)
          return n_data if n_data[:sr_lookup_fields].blank?

          resolve_catalog_items_data(n_data, :sr_lookup_fields) do |item_id, item_field_data, fields|
            resolve_catalog_item_field_data(n_data, item_id, item_field_data, fields)
          end
        end

        def resolve_update_ticket_due_by(n_data)
          return n_data if n_data[:sr_fields].blank?

          resolve_catalog_items_data(n_data, :sr_fields) do |item_id, item_field_data, fields|
            n_data[:item_id] = item_id
            resolve_catalog_item_field_data(n_data, item_id, item_field_data, fields)
          end
        end

        def resolve_catalog_items_data(n_data, node_key, &block)
          sr_data = n_data[node_key]
          new_sr_data = {}
          sr_data.each do |item_id, item_field_data|
            sr_item, fields = fetch_catalog_item_id_fields(item_id)
            next if sr_item.blank?

            yield(sr_item.id, item_field_data, fields)

            new_sr_data[sr_item.id.to_s] = item_field_data
          end
          n_data[node_key] = new_sr_data
          n_data
        end

        # this method is used to transform of catalog sr_lookup_fields , sr_fields and similar str data
        def resolve_catalog_item_field_data(n_data, item_id, item_field_data, fields)
          if item_field_data.is_a?(Hash)
            field = sr_field_by_api_name(fields, item_field_data[:value])
            item_field_data[:value] = n_data[:value] = field.name if field.present?
          elsif item_field_data.is_a?(Array)
            item_field_data.each do |item_field|
              field = sr_field_by_api_name(fields, item_field[:value])

              next if field.blank?
              modify_in_value(n_data, field.name, item_field[:value])
              item_field[:value] = field.name
              item_field.stringify_keys!
            end
          end
        end

        def resolve_catalog_field_value(field_value, field)
          if field_value.is_a?(Array)
            field_value.map! { |val| catalog_item_field_choice(field, val) }
          elsif field_value.present?
            field_value = catalog_item_field_choice(field, field_value)
          end
          field_value
        end

        def catalog_item_field_choice(field, value)
          if field.field_type.eql?('custom_multi_select_dropdown')
            field.choices.detect { |choice| choice.internal_name.eql?(value) }&.id || value
          else
            field.choices.detect { |choice| choice.internal_name.eql?(value) }&.value || value
          end
        end

        def fetch_catalog_item_id_fields(item_id)
          current_context = workspace_config_migration? ? Workspace.current : Account.current
          # not using resolve as of now since it has high impact on both workspace migration and selective sync
          sr_item = Workspace.current.catalog_items.find_by(api_name: item_id.to_s)
          sr_item ||= current_context.catalog_items.find_by(api_name: item_id.to_s)
          fields = sr_item&.flat_fields || {}
          return sr_item, fields
        end

        def modify_in_value(item, new_value, old_value)
          if item[:value].is_a?(Array)
            val_index = item[:value].index(old_value)
            item[:value][val_index] = new_value
          elsif item[:value].eql?(old_value)
            item[:value] = new_value
          end
        end

        def sr_field_by_api_name(fields, field_name)
          field_id = resolve(:CatalogItemFormFieldConfiguration, field_name)
          if field_id.present?
            fields.find { |field| field.safe_send(:id).eql?(field_id) }
          else
            fields.find { |field| field.safe_send(:entity_api_name).eql?(field_name) }
          end
        end

        def resolve_sr_field_refs(n_data)
          n_data.deep_symbolize_keys!
          cat_item, error = resolve_subcon_cat_item_id(n_data[:item_id], n_data)
          return n_data if cat_item.blank? || error
          case
          when n_data[:field_type] == 'nested_field' || n_data[:nested_rules].present?
            resolve_req_item_nested_field_subcon(cat_item, n_data)
          when n_data[:data_source].to_s.starts_with?('bo_')
            resolve_req_item_bo_lookup_subcon(cat_item, n_data)
          when %w(custom_multi_lookup).include?(n_data[:field_type])
            resolve_req_item_lookup_subcon(cat_item, n_data)
          when %w(custom_multi_select_dropdown).include?(n_data[:field_type])
            resolve_req_item_dropdown_subcon(cat_item, n_data)
          else
            resolve_req_item_subcon(cat_item, n_data)
          end
          n_data[:item_id] = cat_item.id.to_s
          n_data
        end

        # {:subconditions=>
        #   {"software_installation::adobe_illustrator_cc@|^_^|@it:it"=>
        #     [{:name=>"software_installation::adobe_illustrator_cc::cf_text",
        #       :operator=>"is",
        #       :value=>"foo",
        #       :field_type=>"custom_text"},
        #      {:name=>"software_installation::adobe_illustrator_cc::cf_number",
        #       :operator=>"greater_than",
        #       :value=>"23",
        #       :field_type=>"custom_number"}]}}

        def resolve_requested_catalog_items(node_data)
          return node_data if node_data[:subconditions].blank?

          keys = node_data[:subconditions].keys
          keys.each do |lhs_cat_item_ws_api_name|
            cat_item_subconditions_data = node_data[:subconditions].delete(lhs_cat_item_ws_api_name)

            id_without_mark, result = InstanceManagement::Utils.test_resolve_static_field(lhs_cat_item_ws_api_name)
            if result
              node_data[:subconditions][id_without_mark] = cat_item_subconditions_data
              next
            end

            lhs_cat_item, error = resolve_subcon_cat_item_id(lhs_cat_item_ws_api_name, {lhs_cat_item_ws_api_name => cat_item_subconditions_data})
            if error
              node_data[:subconditions][lhs_cat_item_ws_api_name] = cat_item_subconditions_data
              next
            end

            cat_item_subconditions_data.each do |cat_item_subcondition|
              case
              when cat_item_subcondition[:field_type] == 'nested_field' || cat_item_subcondition[:nested_rules].present?
                resolve_req_item_nested_field_subcon(lhs_cat_item, cat_item_subcondition)

              when cat_item_subcondition[:data_source].to_s.starts_with?('bo_')
                resolve_req_item_bo_lookup_subcon(lhs_cat_item, cat_item_subcondition)

              when %w(custom_lookup_bigint custom_multi_lookup).include?(cat_item_subcondition[:field_type])
                resolve_req_item_lookup_subcon(lhs_cat_item, cat_item_subcondition)

              when %w(custom_dropdown custom_multi_select_dropdown).include?(cat_item_subcondition[:field_type])
                resolve_req_item_dropdown_subcon(lhs_cat_item, cat_item_subcondition)

              when cat_item_subcondition[:field_type] == 'custom_date' || cat_item_subcondition[:rhs_parent_value].present?
                case cat_item_subcondition[:rhs_parent_value]
                when 'service_request_fields'
                  resolve_req_item_service_req_subcon(lhs_cat_item, cat_item_subcondition)

                when 'ticket'
                  resolve_req_item_ticket_subcon(lhs_cat_item, cat_item_subcondition)

                when 'requester', 'requested_for'
                  resolve_req_item_user_subcon(lhs_cat_item, cat_item_subcondition)

                when 'task'
                  resolve_req_item_task_subcon(lhs_cat_item, cat_item_subcondition)

                else
                  resolve_req_item_subcon(lhs_cat_item, cat_item_subcondition)
                end
              else
                resolve_req_item_subcon(lhs_cat_item, cat_item_subcondition)
              end
            end

            node_data[:subconditions][lhs_cat_item.id.to_s] = cat_item_subconditions_data
          end
        end

        # {:name=>"software_installation::adobe_illustrator_cc::cf_text",
        #   :operator=>"is",
        #   :value=>"foo",
        #   :field_type=>"custom_text"}

        def resolve_req_item_subcon(lhs_cat_item, cat_item_subcondition)
          lhs_cat_item_field, error = resolve_subcon_cat_item_field_key(:name, lhs_cat_item, cat_item_subcondition)
          return if error || !lhs_cat_item_field

          # fallback when the field types are absent
          case
          when lhs_cat_item_field.choices.present?
            ::Utils::TaggedLogger.info('message = Field type absent in condition but item field choices exist '\
              "| field_name = #{lhs_cat_item_field.name} | subcondition_data = #{cat_item_subcondition.inspect}",
              'WorkflowNodeResolution', 'Subconditions')

            cat_item_subcondition[:value] = resolve_catalog_field_value(cat_item_subcondition[:value], lhs_cat_item_field)
          when LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY.key?(lhs_cat_item_field.data_source)
            ::Utils::TaggedLogger.info('message = Field type absent in condition but item field data source exists '\
              "| field_name = #{lhs_cat_item_field.name} | subcondition_data = #{cat_item_subcondition.inspect}",
              'WorkflowNodeResolution', 'Subconditions')

            cat_item_subcondition[:value] = resolve_value(cat_item_subcondition[:value], LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[lhs_cat_item_field.data_source])
          end
        end

        # {:name=>"software_installation::adobe_illustrator_cc::cf_nested1",
        #   :operator=>"is",
        #   :value=>
        #     "software_installation::adobe_illustrator_cc::cf_nested1::alphanum-1",
        #   :rule_type=>"nested_rule",
        #   :nested_rules=>
        #     [{:name=>"software_installation::adobe_illustrator_cc::cf_04_nested2",
        #       :value=>
        #         "software_installation::adobe_illustrator_cc::cf_nested1::alphanum-1::alphanum-a"},
        #     {:name=>"software_installation::adobe_illustrator_cc::cf_03_nested3",
        #       :value=>
        #         "software_installation::adobe_illustrator_cc::cf_nested1::alphanum-1::alphanum-a::alphanum-1a"}],
        #   :field_type=>"nested_field"}

        def resolve_req_item_nested_field_subcon(lhs_cat_item, cat_item_subcondition)
          lhs_cat_item_field, error = resolve_subcon_cat_item_field_key(:name, lhs_cat_item, cat_item_subcondition)
          return if error || !lhs_cat_item_field

          cat_item_subcondition[:value] = resolve_catalog_field_value(cat_item_subcondition[:value], lhs_cat_item_field)

          lhs_nested_fields = lhs_cat_item_field.nested_fields
          cat_item_subcondition[:nested_rules].each do |nested_rule|
            nested_rule[:name], result = InstanceManagement::Utils.test_resolve_static_field(nested_rule[:name])
            next if result

            lhs_nested_field = lhs_nested_fields.detect { |f| f.entity_api_name == nested_rule[:name] }

            if lhs_nested_field.present?
              nested_rule[:name] = lhs_nested_field.name
              nested_rule[:value] = resolve_catalog_field_value(nested_rule[:value], lhs_nested_field)
            else
              InstanceManagement::Utils.log_missing_cat_item_field_in_subcondition(lhs_cat_item.id, nested_rule[:name],
                nested_rule, 'WorkflowNodeResolution')
              raise InstanceManagement::Exceptions::MissingDependencyException.new('Missing Configuration',
                lhs_cat_item.workspace.try(:entity_api_name).inspect, :CatalogItemFormFieldConfiguration, nested_rule[:name]) if selective_sync?
            end
          end
        end

        # {:name=>"software_installation::adobe_illustrator_cc::cf_lookup",  |  {:name=>"software_installation::adobe_illustrator_cc::multilookup",
        #   :operator=>"includes",                                           |    :operator=>"includes_any",
        #   :value=>["asia", "india"],                                       |    :value=>["pranav_surya_freshworks_com"],
        #   :field_type=>"custom_lookup_bigint",                             |    :field_type=>"custom_multi_lookup",
        #   :getter=>"lookup_field",                                         |    :getter=>"lookup_field",
        #   :data_source=>"locations"}                                       |    :data_source=>"agents"}

        def resolve_req_item_lookup_subcon(lhs_cat_item, cat_item_subcondition)
          lhs_cat_item_field, error = resolve_subcon_cat_item_field_key(:name, lhs_cat_item, cat_item_subcondition)
          return if error || !lhs_cat_item_field

          field_name = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[lhs_cat_item_field.data_source] || LookupFields::Constants::ITAM_DATA_SOURCES_TOKEN_BY_KEY[lhs_cat_item_field.data_source]
          cat_item_subcondition[:value] = resolve_value(cat_item_subcondition[:value], field_name)
        end

        # {:name=>"software_installation::adobe_illustrator_cc::multidropdown",         | {:name=>"software_installation::adobe_illustrator_cc::cf_dropdown",
        #   :operator=>"includes_any",                                                  |   :operator=>"includes",
        #   :value=>                                                                    |   :value=>
        #    ["software_installation::adobe_illustrator_cc::multidropdown::numbers-1",  |   ["software_installation::adobe_illustrator_cc::cf_dropdown::alpha-a",
        #     "software_installation::adobe_illustrator_cc::multidropdown::numbers-2"], |   "software_installation::adobe_illustrator_cc::cf_dropdown::alpha-b"],
        #   :field_type=>"custom_multi_select_dropdown",                                |   :field_type=>"custom_dropdown"}
        #   :getter=>"multi_select_field"}                                              |

        def resolve_req_item_dropdown_subcon(lhs_cat_item, cat_item_subcondition)
          lhs_cat_item_field, error = resolve_subcon_cat_item_field_key(:name, lhs_cat_item, cat_item_subcondition)
          return if error || !lhs_cat_item_field

          cat_item_subcondition[:value] = resolve_catalog_field_value(cat_item_subcondition[:value], lhs_cat_item_field)
        end

        # {:name=>"software_installation::all_fields::cf_bolookup",
        #   :operator=>"includes",
        #   :value=>["1"],
        #   :field_type=>"custom_lookup_bigint",
        #   :getter=>"lookup_field",
        #   :data_source=>"bo_1",
        #   :bo_api_name=>"sample"}

        def resolve_req_item_bo_lookup_subcon(lhs_cat_item, cat_item_subcondition)
          lhs_cat_item_field, error = resolve_subcon_cat_item_field_key(:name, lhs_cat_item, cat_item_subcondition)
          return if error || !lhs_cat_item_field

          bo_api_name = cat_item_subcondition.delete(:bo_api_name)
          return if bo_api_name.blank?

          bo_id = resolve(:BusinessObjectConfiguration, bo_api_name)
          if bo_id.present?
            cat_item_subcondition[:data_source] = "bo_#{bo_id}"
          else
            ::Utils::TaggedLogger.info("message = Custom Object referred in subcondion was not found | bo_api_name = #{bo_api_name.inspect} "\
              "| subcondition_data = #{cat_item_subcondition.inspect}", 'WorkflowNodeResolution', 'Subconditions')
          end
        end

        # {:name=>"software_installation::adobe_illustrator_cc::cf_datetime",
        #  :operator=>"is",
        #  :value=>"software_installation::all_fields::cf_date2",
        #  :sr_fields=>
        #   {:"software_installation::all_fields@|^_^|@it:it"=>
        #     {:name=>"all fields.date2",
        #      :value=>"software_installation::all_fields::cf_date2"}},
        #  :rhs_parent_value=>"service_request_fields",
        #  :rhs_field_type=>"date",
        #  :rhs_item_id=>"software_installation::all_fields@|^_^|@it:it",
        #  :field_type=>"custom_date"}

        def resolve_req_item_service_req_subcon(lhs_cat_item, cat_item_subcondition)
          lhs_cat_item_field, error = resolve_subcon_cat_item_field_key(:name, lhs_cat_item, cat_item_subcondition)
          return if error || !lhs_cat_item_field

          cat_item_subcondition[:rhs_item_id], result = InstanceManagement::Utils.test_resolve_static_field(cat_item_subcondition[:rhs_item_id])
          return if result

          rhs_cat_item, error = resolve_subcon_cat_item_id(cat_item_subcondition[:rhs_item_id], cat_item_subcondition)
          return if error

          cat_item_subcondition[:rhs_item_id] = rhs_cat_item.id.to_s
          rhs_cat_item_field, error = resolve_subcon_cat_item_field_key(:value, rhs_cat_item, cat_item_subcondition)
          return if error || !rhs_cat_item_field || cat_item_subcondition[:sr_fields].blank?

          # {:sr_fields=>
          #   {:"software_installation::all_fields@|^_^|@it:it"=>
          #     {:name=>"all fields.date2",
          #      :value=>"software_installation::all_fields::cf_date2"}}}

          keys = cat_item_subcondition[:sr_fields].keys
          keys.each do |sr_field_item_ws_api_name|
            sr_field_data = cat_item_subcondition[:sr_fields].delete(sr_field_item_ws_api_name)
            sr_field_data.stringify_keys!

            id_without_mark, result = InstanceManagement::Utils.test_resolve_static_field(sr_field_item_ws_api_name)
            if result
              cat_item_subcondition[:sr_fields][id_without_mark] = sr_field_data
              next
            end

            sr_field_cat_item, error = resolve_subcon_cat_item_id(sr_field_item_ws_api_name, sr_field_data)
            if error
              cat_item_subcondition[:sr_fields][sr_field_item_ws_api_name] = sr_field_data
              next
            end

            resolve_subcon_cat_item_field_key('value', sr_field_cat_item, sr_field_data)
            cat_item_subcondition[:sr_fields][sr_field_cat_item.id.to_s] = sr_field_data
          end
        end

        # {:name=>"software_installation::all_fields::cf_date2",
        #   :operator=>"greater_than",
        #   :value=>"date1@|^_^|@it:it",
        #   :rhs_field_type=>"date",
        #   :rhs_parent_value=>"ticket",
        #   :rhs_multilevel_key=>"Ticket Fields",
        #   :rhs_multilevel_label=>"Ticket Fields.date1",
        #   :field_type=>"custom_date"}

        def resolve_req_item_ticket_subcon(lhs_cat_item, cat_item_subcondition)
          lhs_cat_item_field, error = resolve_subcon_cat_item_field_key(:name, lhs_cat_item, cat_item_subcondition)
          return if error || !lhs_cat_item_field

          cat_item_subcondition[:value], result = InstanceManagement::Utils.test_resolve_static_field(cat_item_subcondition[:value])
          return if result

          rhs_ticket_field, ws = ticket_field_by_api_names(cat_item_subcondition[:value])
          if rhs_ticket_field.blank?
            ::Utils::TaggedLogger.info("message = Ticket field in sub condition was not found | field_api_name = #{cat_item_subcondition[:value].inspect} "\
              "| subcondition_data = #{cat_item_subcondition.inspect}", 'WorkflowNodeResolution', 'Subconditions')
            raise InstanceManagement::Exceptions::MissingDependencyException.new('Missing Configuration',
              ws.try(:entity_api_name).inspect, :TicketFieldConfiguration, cat_item_subcondition[:value]) if selective_sync?
            return
          end

          cat_item_subcondition[:value] = rhs_ticket_field.name
        end

        # {:name=>"software_installation::all_fields::cf_datetime",
        #   :operator=>"is_not",
        #   :value=>"date",
        #   :rhs_field_type=>"date",
        #   :rhs_parent_value=>"requester",
        #   :rhs_multilevel_key=>"Requester Fields",
        #   :rhs_multilevel_label=>"Requester Fields.date",
        #   :field_type=>"custom_date"}

        def resolve_req_item_user_subcon(lhs_cat_item, cat_item_subcondition)
          lhs_cat_item_field, error = resolve_subcon_cat_item_field_key(:name, lhs_cat_item, cat_item_subcondition)
          return if error || !lhs_cat_item_field

          cat_item_subcondition[:value], result = InstanceManagement::Utils.test_resolve_static_field(cat_item_subcondition[:value])
          return if result

          rhs_user_field = Account.current.contact_form.contact_fields_from_cache.detect { |f| f.entity_api_name == cat_item_subcondition[:value] }
          rhs_user_field ||= begin
            ::Utils::TaggedLogger.info('message = Trying to find User field post clearing cache', 'WorkflowNodeResolution', 'Subconditions')
            Account.current.contact_form.clear_contact_fields_cache
            Account.current.contact_form.contact_fields_from_cache.detect { |f| f.entity_api_name == cat_item_subcondition[:value] }
          end

          if rhs_user_field.blank?
            ::Utils::TaggedLogger.info("message = User field in sub condition was not found | field_api_name = #{cat_item_subcondition[:value].inspect} "\
              "| subcondition_data = #{cat_item_subcondition.inspect}", 'WorkflowNodeResolution', 'Subconditions')
            raise InstanceManagement::Exceptions::MissingDependencyException.new('Missing Configuration',
              Workspace.current.try(:entity_api_name).inspect, :UserFieldConfiguration, cat_item_subcondition[:value]) if selective_sync?
            return
          end

          cat_item_subcondition[:value] = rhs_user_field.name
        end

        # {:name=>"software_installation::all_fields::cf_date2", |  {:name=>"software_installation::all_fields::cf_date2",
        #  :operator=>"greater_than",                            |   :operator=>"is_not",
        #  :value=>"cf_datetime",                                |   :value=>"@|x_x|@planned_start_date",
        #  :rhs_field_type=>"date_time",                         |   :rhs_field_type=>"date_time",
        #  :rhs_parent_value=>"task",                            |   :rhs_parent_value=>"task",
        #  :rhs_multilevel_key=>"Task Fields",                   |   :rhs_multilevel_key=>"Task Fields",
        #  :rhs_multilevel_label=>"Task Fields.datetime",        |   :rhs_multilevel_label=>"Task Fields.Planned Start Date",
        #  :field_type=>"custom_date"}                           |   :field_type=>"custom_date"}

        def resolve_req_item_task_subcon(lhs_cat_item, cat_item_subcondition)
          lhs_cat_item_field, error = resolve_subcon_cat_item_field_key(:name, lhs_cat_item, cat_item_subcondition)
          return if error || !lhs_cat_item_field

          cat_item_subcondition[:value], result = InstanceManagement::Utils.test_resolve_static_field(cat_item_subcondition[:value])
          return if result

          rhs_task_field = Account.current.task_fields_from_cache(:ticket).detect { |f| f.entity_api_name == cat_item_subcondition[:value] }
          rhs_task_field ||= begin
            ::Utils::TaggedLogger.info('message = Trying to find Task field post clearing cache', 'WorkflowNodeResolution', 'Subconditions')
            Account.current.clear_task_fields_from_cache(:ticket)
            Account.current.task_fields_from_cache(:ticket).detect { |f| f.entity_api_name == cat_item_subcondition[:value] }
          end

          if rhs_task_field.blank?
            ::Utils::TaggedLogger.info("message = Task field in sub condition was not found | field_api_name = #{cat_item_subcondition[:value].inspect} "\
              "| subcondition_data = #{cat_item_subcondition.inspect}", 'WorkflowNodeResolution', 'Subconditions')
            raise InstanceManagement::Exceptions::MissingDependencyException.new('Missing Configuration',
              Workspace.current.try(:entity_api_name).inspect, :TicketTaskFieldConfiguration, cat_item_subcondition[:value]) if selective_sync?
            return
          end

          cat_item_subcondition[:value] = rhs_task_field.name
        end

        def resolve_subcon_cat_item_id(cat_item_ws_api_name, subconditions_data)
          cat_item_api_name, ws_api_name = InstanceManagement::Utils.item_and_ws_api_names_by_key(cat_item_ws_api_name)
          cat_item, ws = cat_item_by_api_names(cat_item_api_name, ws_api_name)

          if cat_item.present?
            [cat_item, false]
          else
            InstanceManagement::Utils.log_missing_cat_item_in_subcondition(cat_item_api_name, subconditions_data, 'WorkflowNodeResolution')
            raise InstanceManagement::Exceptions::MissingDependencyException.new('Missing Configuration',
              ws.try(:entity_api_name).inspect, :CatalogItemConfiguration, cat_item_api_name) if selective_sync?
            [nil, true]
          end
        end

        def resolve_subcon_cat_item_field_key(key, cat_item, subconditions_data)
          subconditions_data[key], result = InstanceManagement::Utils.test_resolve_static_field(subconditions_data[key])
          return [nil, false] if result

          cat_item_field = cat_item.flat_fields.detect { |f| f.entity_api_name == subconditions_data[key] }
          if cat_item_field.present?
            subconditions_data[key] = cat_item_field.name
            [cat_item_field, false]
          else
            InstanceManagement::Utils.log_missing_cat_item_field_in_subcondition(cat_item.id, subconditions_data[key],
              subconditions_data, 'WorkflowNodeResolution')
            raise InstanceManagement::Exceptions::MissingDependencyException.new('Missing Configuration',
              cat_item.workspace.try(:entity_api_name).inspect, :CatalogItemFormFieldConfiguration, subconditions_data[key]) if selective_sync?
            [nil, true]
          end
        end

        def cat_item_by_api_names(cat_item_api_name, ws_api_name)
          cat_item = nil
          ws = nil

          if workspace_config_migration?
            ws = Workspace.current
            cat_item = context_cat_item_by_api_name(ws, ws.entity_api_name, cat_item_api_name)
            return [cat_item, ws]
          end

          if ws_api_name.present?
            if ws_api_name != InstanceManagement::Utils::NO_WS_API_NAME
              ws = InstanceManagement::Utils.ws_by_api_name(ws_api_name)
              cat_item = context_cat_item_by_api_name(ws, ws_api_name, cat_item_api_name) if ws.present?
            end
          else
            ws = Workspace.current
            cat_item = context_cat_item_by_api_name(ws, ws.entity_api_name, cat_item_api_name)
            cat_item ||= context_cat_item_by_api_name(Account.current, ::InstanceManagement::Utils::NO_WS_API_NAME, cat_item_api_name)
          end
          [cat_item, ws]
        end

        def ticket_field_by_api_names(ticket_field_ws_api_name)
          ticket_field_api_name, ws_api_name = InstanceManagement::Utils.item_and_ws_api_names_by_key(ticket_field_ws_api_name)
          ticket_field = nil
          ws = nil
          if ws_api_name.present?
            if ws_api_name != InstanceManagement::Utils::NO_WS_API_NAME
              if workspace_config_migration?
                gws = Account.current.global_workspace_from_cache
                gws ||= begin
                  Account.current.clear_global_workspace_cache
                  Account.current.global_workspace_from_cache
                end
                ws = (ws_api_name == gws.entity_api_name) ? gws : Workspace.current
              else
                ws = InstanceManagement::Utils.ws_by_api_name(ws_api_name)
              end
              if ws.present?
                ticket_field = ws.all_ticket_fields_from_cache.detect do |f|
                  f.workspace_id == ws.display_id && f.entity_api_name == ticket_field_api_name
                end
                ticket_field ||= begin
                  ::Utils::TaggedLogger.info('message = Trying to find Ticket field post clearing cache', 'WorkflowNodeResolution', 'Subconditions')
                  ws.clear_all_ticket_fields_from_cache
                  ws.all_ticket_fields_from_cache.detect do |f|
                    f.workspace_id == ws.display_id && f.entity_api_name == ticket_field_api_name
                  end
                end
              end
            end
          else
            ws = Workspace.current
            ticket_field = ws.all_ticket_fields_from_cache.detect { |f| f.entity_api_name == ticket_field_api_name }
            ticket_field ||= begin
              ::Utils::TaggedLogger.info('message = Trying to find Ticket field post clearing cache', 'WorkflowNodeResolution', 'Subconditions')
              ws.clear_all_ticket_fields_from_cache
              ws.all_ticket_fields_from_cache.detect { |f| f.entity_api_name == ticket_field_api_name }
            end
          end
          [ticket_field, ws]
        end

        def context_cat_items_lfu(context_api_name)
          @_context_cat_items_lfu ||= {}
          @_context_cat_items_lfu[context_api_name] ||= ::Utils::Lfu.new(20)
        end

        def context_cat_item_by_api_name(context, context_api_name, cat_item_api_name)
          lfu = context_cat_items_lfu(context_api_name)
          item = lfu.get(cat_item_api_name)
          item || begin
            t = context.catalog_items.active.find_by(api_name: cat_item_api_name)
            t && lfu.put(context_api_name, t)
            t
          end
        end

        def resolve_object_reference(fs_object, type)
          return if fs_object.blank?
          fs_object_value = fs_object.dig(:value) || fs_object.dig('value')
          fs_object_name = fs_object.dig(:name) || fs_object.dig('name')
          return if fs_object_value.blank? || fs_object_name.blank?
          resolved_value = resolve_field_value_by_type(fs_object_name, fs_object_value)
          return if resolved_value.blank?
          # Handle both symbol and string keys as subflow def uses symbol key and workflow node uses string key
          [:value, 'value'].each do |key|
            fs_object[key] = resolved_value.to_s if fs_object.key?(key)
          end
        end

        def resolve_evaluate_on(output_value, output)
          return output_value if output_value.blank? || !output_value.is_a?(Hash)
          normalized_output = output_value.transform_keys(&:to_sym)
          evaluate_type = normalized_output[:evaluate_type]
          evaluate_on = normalized_output[:evaluate_on]
          resolved_value = resolve_field_value_by_type(evaluate_type, evaluate_on)
          if resolved_value.present?
            resolved_value_str = resolved_value.to_s
            # Handle both symbol and string keys as subflow def uses symbol key and workflow node uses string key
            [:evaluate_on, 'evaluate_on'].each do |key|
              output_value[key] = resolved_value_str if output_value.key?(key)
            end
          end
          normalized_output = output_value.transform_keys(&:to_sym)
          resolve_evaluate_on_condition_value(normalized_output, output).as_json
        end

        def resolve_evaluate_on_condition_value(output_value, output)
          return output_value if output_value.key?(:parent_type) && %w(reader input output subflow).include?(output_value.dig(:parent_type))
          orginal_evaluate_on = evaluate_on
          if output_value[:parent_value].eql?('service_request_fields')
            output_value = resolve_reader_sr_placeholder(output_value)
          elsif output_value.key?(:parent_value)
            self.evaluate_on = 'requester' if output_value[:parent_value].eql?('requested_for_fields') || output_value[:parent_value].eql?('requester_fields')
            self.evaluate_on = output_value[:parent_value].split('_')[0] if output_value[:parent_value].in?(%w(ticket_fields problem_fields change_fields release_fields))
            field_type = :custom_lookup if output_value[:lookup_type].present?
            output_value[:value] = resolve_field_name(output_value[:value], field_type)
            resolve_reader_nested_rules(output_value)
          else
            fs_object_value = output_value.dig(:value)
            fs_object_name = output_value.dig(:evaluate_type)
            return unless (fs_object_value.present? && fs_object_name.present?) || (output.dig(:type).to_s.eql?(Workflow::SubflowDef::DATA_TYPES[:fs_object].to_s))
            resolved_value = resolve_objects_value_by_type(fs_object_name, fs_object_value)
            output_value[:value] = resolved_value.to_s if resolved_value.present?
          end
          self.evaluate_on = orginal_evaluate_on
          output_value
        end

        def resolve_objects_value_by_type(object_type, value)
          object_config = get_object_configuration(object_type)
          return nil if object_config.blank?
          resolved_value = resolve(object_config[:configuration_type], value)
          return resolved_value unless object_type.to_sym.eql?(:agents)
          Account.current.agents.find_by(id: resolved_value)&.user_id
        end

        def resolve_field_value_by_type(obj_type, field_value)
          original_evaluate_on = evaluate_on
          resolved_value = case obj_type
          when 'custom_objects'
            resolve(:'BusinessObjectConfiguration', field_value)
          when 'task_fields'
            self.evaluate_on = 'task'
            task_form_mod = module_name.to_s.include?('task') ? parent_entity : module_name
            task_fields = Task::TaskFormHelper.task_form_fields(Account.current, task_form_mod)
            task_field = task_fields.find { |field| field.api_name.to_s == field_value.to_s }
            return field_value if task_field.blank?
            resolve_field_from_api_name(task_field.api_name, task_field.field_type)
          when *MODULE_FIELD_TYPES
            self.evaluate_on = obj_type.split('_')[0]
            module_fields = obj_type.to_sym.eql?(:ticket_fields) ? Workspace.current.active_ticket_fields_from_cache : Workspace.current.safe_send("#{obj_type}_from_cache")
            module_field = module_fields.find { |field| field.api_name.to_s == field_value.to_s }
            return field_value if module_field.blank?
            resolve_field_from_api_name(module_field.api_name, module_field.field_type)
          end
          self.evaluate_on = original_evaluate_on
          resolved_value
        end

        def resolve_field_from_api_name(field_name, field_type)
          return field_name if field_name.in?(DEFAULT_FIELD) && !entity_field
          field_id = resolve(custom_field_module_type, field_name) unless field_name.in?(SKIP_RESOLVE_FIELD_NAME)
          return field_name if field_id.blank?
          field = fields_list.detect { |field| field.id.eql?(field_id) }
          return field_id if field.blank? && field_id.is_a?(String)
          if field_type.in?(Va::WfAutomationDefinition::CUSTOM_FIELD_FOR_COL_NAME)
            field_column_name(field)
          else
            field.name
          end
        end
      end
    end
  end
end
# rubocop:enable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Metrics/MethodLength, Metrics/AbcSize, Cop/CopDisableFinder
