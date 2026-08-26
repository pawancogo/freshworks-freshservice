# frozen_string_literal: true
class PlaceholderUtils
  SKIPPABLE_FIELDS = {
    requester: [:reporting_manager, :email, :department],
    requested_for: [:reporting_manager, :email, :department]
  }.freeze

  class << self
    def get_placeholders(placeholder_types: nil)
      result = []
      types_to_include = placeholder_types || [:requester, :requested_for]
      types_to_include.each do |type|
        placeholders = send("#{type}_placeholders")
        result.push(placeholders)
      end
      result
    end

    def get_placeholders_by_dom_type(dom_type: nil, placeholder_types: nil)
      all_placeholders = get_placeholders(placeholder_types: placeholder_types)
      return all_placeholders if dom_type.nil?
      filter_placeholders_by_dom_type(all_placeholders, dom_type)
    end

    def filter_placeholders_by_dom_type(placeholder_modules, dom_type)
      placeholder_modules.each do |mod|
        mod[:placeholders].each do |group|
          group[:placeholders].reject! do |ph|
            ph[:placeholders].reject! { |nested| nested[:dom_type] != dom_type } if ph[:placeholders]
            ph[:dom_type] != dom_type
          end
        end
      end
      placeholder_modules
    end

    def requester_placeholders(association_name = 'ticket')
      entity_key = WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('requester_name_key')
      build_user_placeholders(association_name, entity_key, :requester)
    end

    def requested_for_placeholders(association_name = 'ticket')
      build_user_placeholders(association_name, 'actual_requester', :requested_for)
    end

    def build_user_placeholders(association_name, entity_key, type)
      groups = build_field_group_placeholders(association_name, entity_key, type)
      append_additional_placeholders(groups, type, association_name, entity_key)
      build_module(name: type.to_s, placeholders: groups.values)
    end

    def build_field_group_placeholders(association_name, requester_key, type)
      requester_fields = Account.current.contact_form.public_contact_fields_from_cache
      groups = {}
      requester_fields.each do |field|
        next if SKIPPABLE_FIELDS[type].include?(field.name.to_sym)

        placeholder = build_placeholder(
          name: "#{association_name}_#{requester_key}_#{field.name}", label: field.label,
          value: "{{#{association_name}.#{requester_key}.#{field.name}}}", dom_type: field.dom_type.to_s
        )
        map_placeholder_to_group(groups, field.user_field_group.name, placeholder, field.user_field_group)
      end
      groups
    end

    def map_placeholder_to_group(groups, group_name, placeholder, user_field_group)
      if groups.key?(group_name)
        groups[group_name][:placeholders] << placeholder
      else
        groups[group_name] = build_group(
          name: group_name, label: user_field_group.label, visibility: user_field_group.visibility, placeholders: [placeholder]
        )
      end
    end

    def append_additional_placeholders(groups, module_type, association_name, entity_key)
      send("#{module_type}_additional_placeholders", association_name, entity_key).each do |placeholder|
        map_placeholder_to_group(groups, placeholder.delete(:group), placeholder, nil)
      end
      groups
    end

    def requester_additional_placeholders(association_name, entity_key)
      [
        build_nested_placeholder(
          name: "#{association_name}_#{entity_key}_reporting_manager_name", label: I18n.t("user.reporting_manager"), value: "{{#{association_name}.#{entity_key}.reporting_manager.name}}", dom_type: 'text',
          nested_configs: [
            { name: "#{association_name}_#{entity_key}_reporting_manager_id", label: I18n.t("user.reporting_manager_id"), value: "{{#{association_name}.#{entity_key}.reporting_manager.id}}", dom_type: 'number' },
            { name: "#{association_name}_#{entity_key}_reporting_manager_email", label: I18n.t("user.reporting_manager_email"), value: "{{#{association_name}.#{entity_key}.reporting_manager.email}}", dom_type: 'text' }
          ]
        ).merge(group: ::UserFieldGroup::ADDITIONAL_INFORMATION_GROUP_NAME),
        build_placeholder(
          name: "#{association_name}_#{entity_key}_email", label: CustomTranslate.by_strategy("custom_reports.ticket.field.req_email"), value: "{{#{association_name}.#{entity_key}.email}}", dom_type: 'text'
        ).merge(group: ::UserFieldGroup::BASIC_INFORMATION_GROUP_NAME),
        build_placeholder(
          name: "#{association_name}_#{entity_key}_id", label: CustomTranslate.by_strategy('admin.placeholders.requester_id'), value: "{{#{association_name}.#{entity_key}.id}}", dom_type: 'number'
        ).merge(group: ::UserFieldGroup::ADDITIONAL_INFORMATION_GROUP_NAME),
        build_placeholder(
          name: "#{association_name}_#{entity_key}_name", label: CustomTranslate.by_strategy('contact_name'), value: "{{#{association_name}.#{entity_key}.name}}", dom_type: 'text'
        ).merge(group: ::UserFieldGroup::BASIC_INFORMATION_GROUP_NAME)
      ]
    end

    def requested_for_additional_placeholders(association_name, entity_key)
      [
        build_nested_placeholder(
          name: "#{association_name}_#{entity_key}_reporting_manager_name", label: I18n.t("user.reporting_manager"), value: "{{#{association_name}.#{entity_key}.reporting_manager.name}}", dom_type: 'text',
          nested_configs: [
            { name: "#{association_name}_#{entity_key}_reporting_manager_id", label: I18n.t("user.reporting_manager_id"), value: "{{#{association_name}.#{entity_key}.reporting_manager.id}}", dom_type: 'number' },
            { name: "#{association_name}_#{entity_key}_reporting_manager_email", label: I18n.t("user.reporting_manager_email"), value: "{{#{association_name}.#{entity_key}.reporting_manager.email}}", dom_type: 'text' }
          ]
        ).merge(group: ::UserFieldGroup::ADDITIONAL_INFORMATION_GROUP_NAME),
        build_placeholder(
          name: "#{association_name}_#{entity_key}_email", label: I18n.t('custom_reports.ticket.field.req_for_email'), value: "{{#{association_name}.#{entity_key}.email}}", dom_type: 'text'
        ).merge(group: ::UserFieldGroup::BASIC_INFORMATION_GROUP_NAME),
        build_placeholder(
          name: "#{association_name}_#{entity_key}_id", label: CustomTranslate.by_strategy('admin.placeholders.requested_for_id'), value: "{{#{association_name}.#{entity_key}.id}}", dom_type: 'number'
        ).merge(group: ::UserFieldGroup::ADDITIONAL_INFORMATION_GROUP_NAME),
        build_placeholder(
          name: "#{association_name}_#{entity_key}_name", label: I18n.t('requested_for_name'), value: "{{#{association_name}.#{entity_key}.name}}", dom_type: 'text'
        ).merge(group: ::UserFieldGroup::BASIC_INFORMATION_GROUP_NAME)
      ]
    end

    private

    def build_placeholder(name:, label:, value:, dom_type:, desc: '', placeholder_type: nil, placeholders: nil)
      { name: name, label: label, desc: desc, value: value, dom_type: dom_type }
        .tap { |h| h[:placeholder_type] = placeholder_type if placeholder_type }
        .tap { |h| h[:placeholders] = placeholders if placeholders }
    end

    def build_nested_placeholder(name:, label:, value:, dom_type:, placeholder_type: 'nested', nested_configs: [])
      build_placeholder(
        name: name, label: label, value: value, dom_type: dom_type,
        placeholder_type: placeholder_type,
        placeholders: nested_configs.map { |cfg| build_placeholder(**cfg) }
      )
    end

    def build_group(name:, label:, visibility:, placeholders: [])
      { name: name, label: label, visibility: visibility, type: 'group', placeholders: placeholders }
    end

    def build_module(name:, placeholders: [])
      { name: name, type: 'module', placeholders: placeholders }
    end
  end
end
