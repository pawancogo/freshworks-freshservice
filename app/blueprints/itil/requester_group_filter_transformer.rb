# frozen_string_literal: true
module Itil
  class RequesterGroupFilterTransformer < InstanceManagementTransformer
    def transform(result_hash, object, options = {})
      filter_hash = object.filter_data
      result_hash.merge!({filter_data: {}}) and return if filter_hash.blank?
      filter_data = filter_hash[:filters]
      filter_data.each do |filter|
        tranform_custom_field(filter) if filter_field?(filter['name'])
        next unless %w[reporting_manager_id location departments].include?(filter['name'])
        filter['value'] = case filter['name']
        when 'reporting_manager_id'
          transform_reporting_managers(filter['value'])
        when 'location'
          transform_location(filter['value'])
        when 'departments'
          transform_departments(filter['value'])
        end
      end
      filter_hash[:filters] = filter_data
      result_hash.merge!({filter_data: filter_hash})
    end

    private

    def transform_reporting_managers(value)
      user_map = Account.current.users.where(id: value).index_by(&:id)
      value.map do |user_id|
        # next unless user_map.key?(user_id.to_i)
        user = user_map[user_id.to_i]
        construct_dependency(user, user_id, :UserConfiguration)
      end.compact
    end

    def transform_location(value)
      location = Account.current.cmdb_locations.find_by(id: value)
      construct_dependency(location, value, :LocationConfiguration)
    end

    def transform_departments(value)
      if value.is_a?(Array)
        department_map = Account.current.departments.where(id: value).index_by(&:id)
        value.map do |dep_id|
          # next unless department_map.key?(dep_id.to_i)
          dept = department_map[dep_id.to_i]
          construct_dependency(dept, dep_id, :DepartmentConfiguration)
        end.compact
      else
        dept = Account.current.departments.find_by(id: value)
        construct_dependency(dept, value, :DepartmentConfiguration)
      end
    end

    def filter_field?(name)
      field_list.collect(&:name).include?(name)
    end

    def field_list
      Account.current.contact_form.all_custom_filter_fields
    end

    def tranform_custom_field(filter)
      field = field_list.detect { |f| f.name.include?(filter['name']) }
      filter['name'] = construct_dependency(field, filter['name'], :UserFieldConfiguration)
      filter['value'] = transform_choice(field, filter['value']) if field.field_type == :custom_dropdown
      filter
    end

    def transform_choice(field, value)
      choice = field.custom_field_choices.detect { |choice| choice.value == value }
      construct_dependency(choice, value, :ContactFieldChoiceConfiguration)
    end
  end
end
