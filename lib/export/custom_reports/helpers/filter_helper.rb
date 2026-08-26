# frozen_string_literal: true

class Export::CustomReports::Helpers::FilterHelper
  def initialize(module_name)
    @module_name = module_name
  end

  def generate_equation(filters)
    return '()' if filters.blank?
    safe_send("generate_#{@module_name}_equation", filters)
  end

  private

  def default_equation(filters)
    equation = []
    index = 1
    filters.each do |filter|
      if filter[:ignore]
        index += 1
      elsif filter[:nested_fields].present?
        equation << "#{Array(index..(index + filter[:nested_fields].length)).join('A')}"
        index += (1 + filter[:nested_fields].length) # current parent field(1) + nested fields.size
      else
        equation << index
        index += 1
      end
    end
    "(#{equation.join('A')})"
  end

  def generate_cmdb_equation(filters)
    equation = ''
    cloned_filters = filters.deep_dup
    filter_groups = group_filters(cloned_filters)
    duplicate_filters = filter_groups["default"]
    ci_type_filter = duplicate_filters.find { |filter| filter[:name] == 'ci_type_id' && filter[:custom] }
    if ci_type_filter.present?
      asset_family_filter = duplicate_filters.find { |filter| filter[:name] == 'Asset Family List' }
      equation = "(#{asset_family_filter[:index]}O#{ci_type_filter[:index]})"
      ci_type_filter[:ignore] = asset_family_filter[:ignore] = true
    end
    equation = equation.present? ? "#{equation}A#{default_cmdb_equation(duplicate_filters)}" : default_cmdb_equation(duplicate_filters)
    filter_groups.each do |key, value|
      next if key == "default"
      equation = "#{equation}A#{form_advanced_filter(value)}"
    end
    "(#{equation})"
  end

  def group_filters(filters)
    grouped_filters = {}
    index = 0
    filters.each_with_index do |filter|
      id = filter[:group_id].nil? ? "default" : filter[:group_id]
      grouped_filters[id] = [] if grouped_filters[id].blank?
      filter[:index] = index + 1
      grouped_filters[id] << filter
      index += 1
      filter[:nested_fields].each do |ftr|
        id = ftr[:group_id].nil? ? "default" : ftr[:group_id]
        grouped_filters[id] = [] if grouped_filters[id].blank?
        ftr[:index] = index + 1
        grouped_filters[id] << ftr
        index += 1
      end
    end
    grouped_filters
  end

  def form_advanced_filter(filters)
    equation = '('
    should_add_op = false
    filters.each do |filter|
      equation = "#{equation}#{filter[:combining_operator]}" if should_add_op
      equation = "#{equation}#{filter[:index]}"
      should_add_op = true
    end
    "#{equation})"
  end

  def default_cmdb_equation(filters)
    equation = []
    filters.each do |filter|
      next if filter[:ignore]
      equation << filter[:index]
    end
    "(#{equation.join('A')})"
  end

  alias_method :generate_ticket_equation, :default_equation
  alias_method :generate_change_equation, :default_equation
end
