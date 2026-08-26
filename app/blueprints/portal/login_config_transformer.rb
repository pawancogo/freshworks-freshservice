# frozen_string_literal: true

class Portal::LoginConfigTransformer < Blueprinter::Transformer # rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
  LOOKUP_FIELDS = %w[department_ids reporting_manager_id location_id].freeze

  def transform(result_hash, _object, _options = {})
    configs = result_hash[:configs]
    return unless configs.is_a?(Hash)

    result_hash[:configs] = enrich_configs(configs.deep_dup)
  end

  private

  def enrich_configs(configs)
    traverse_config(configs) { |filter| transform_filter(filter) }
    configs
  end

  def traverse_config(node, &block)
    return unless node.is_a?(Hash)

    %w[all any].each do |key|
      node[key]&.each { |child| traverse_config(child, &block) } if node[key].is_a?(Array)
    end
    yield(node) if node.key?('name') || node.key?(:name)
  end

  def transform_filter(filter)
    name = (filter['name'] || filter[:name]).to_s
    return filter unless LOOKUP_FIELDS.include?(name)

    ids = Array.wrap(filter['value'] || filter[:value])
    filter['selected_choices'] = resolve(name, ids)
    filter
  end

  def resolve(field_name, ids)
    account = Account.current
    case field_name
    when 'department_ids'
      account.departments.where(id: ids).map { |d| { value: d.id, name: d.name } }
    when 'reporting_manager_id'
      account.all_users.where(id: ids).map { |u| { value: u.id, name: u.name } }
    when 'location_id'
      account.cmdb_locations.where(id: ids).map { |l| { value: l.id, name: l.name } }
    else
      []
    end
  end
end
