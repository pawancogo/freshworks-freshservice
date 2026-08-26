# frozen_string_literal: true
class DataMigration < ActiveRecord::Base
  include SanitizeSerializeValues
  include DataMigrationConstants
  include Task::FilterConstants
  include DataMigrationHelper
  self.primary_key = :id
  belongs_to_account

  default_scope { order("created_at DESC") }

  scope :visible, -> { where(status: [MIGRATION_STATUS[:failed], MIGRATION_STATUS[:completed]]) }

  has_many :attachments, as: :attachable, class_name: 'Helpdesk::Attachment', dependent: :destroy

  belongs_to :created_by, class_name: "User", foreign_key: :created_by

  before_save :sanitize_config_data

  DATA_MIGRATION_ATTRIBUTES = %w[total_count moved_count triggered_at mapping_id source_workspace_id target_workspace_id error_details].freeze

  ATTRIBUTE_MAPPING = {
    "source_workspace_id": "source_ws_id",
    "target_workspace_id": "target_ws_id"
  }.with_indifferent_access.freeze

  DATA_MIGRATION_ATTRIBUTES.each do|key|
    define_method "#{key}" do
      data[ATTRIBUTE_MAPPING[key] || key] if data
    end

    define_method "#{key}=" do |value|
      data = self.data || {}
      data["#{ATTRIBUTE_MAPPING[key] || key}"] = value
      self.config_data = data
    end
  end

  def data
    val = read_attribute(:data)
    val.is_a?(String) ? JSON.parse(val) : val
  end

  def sanitize_config_data
    sanitize_hash_values data
  end

  def config_data=(value)
    self[:data] = value.to_json unless value.nil?
  end

  def filter_hash=(filters)
    filter_data = config || {}
    filter_data["filter_hash"] = filters
    self.config = filter_data
  end

  def filter_hash
    config["filter_hash"] if config.is_a?(Hash) && config.key?("filter_hash")
  end

  def humanize_filters
    filters = filter_hash.deep_dup.reject! { |f| FILTER_REJECT_FIELDS.include? f["condition"] }
    source_workspace = Account.current.workspaces.visible.find_by(display_id: source_workspace_id)
    filters.each do |query|
      module_name = MIGRATION_TYPE.key(migration_type).to_s
      name = (query["ff_name"] == "default") ? query["condition"] : query["ff_name"]
      name = FIELD_NAME_CHANGE_INVERT[name].to_s if module_name == 'ticket' && FIELD_NAME_CHANGE_INVERT.include?(name)
      if OTHER_FILTER_FIELDS.include? name
        query["condition"] = OTHER_FILTER_FIELDS[name]
        next
      elsif name == 'requester'
        query['value'] = Account.current.users.find_by(id: query['value'])&.name
      end
      label = fetch_module_field_label(module_name, source_workspace, name)
      query['value'] = humanize_value(name, query['value'], query['operator'], module_name)
      query["condition"] = label
    end
    filters
  end

  private

  def fetch_module_field_label(module_name, source_workspace, name)
    if module_name.eql?('ticket')
      source_workspace&.all_ticket_fields_from_cache&.detect { |field| field.name == name }&.label
    elsif module_name.eql?('task')
      filter_module_fields = task_common_ff(TASK_COMMON_FILTER_FIELD_NAMES).detect { |field| field[:name] == name }
      return filter_module_fields[:label] if filter_module_fields
    end
  end

  def humanize_value(condition, value, operator, module_name)
    mappings = values_mappings(condition, module_name)&.transform_keys(&:to_s)&.with_indifferent_access
    humanized_value = value
    humanize_filter_mappings(humanized_value, value, operator, mappings)
  end

  def humanize_filter_mappings(humanized_value, value, operator, mappings)
    case operator
    when 'is'
      humanized_value = mappings[value.to_s] || value if mappings.present?
    when 'is_in'
      humanized_value = value.split(',').map { |v| mappings[v.to_s] || v }.join(', ') if mappings.present?
    end
    humanized_value
  end

  def values_mappings(field_type, module_name)
    case field_type.to_sym
    when :status
      case module_name.to_sym
      when :ticket
        Helpdesk::TicketStatus.status_names_from_cache(Account.current).to_h
      when :task
        Export::Project::Constants::TASK_STATUS.to_h.invert
      end
    when :source
      Helpdesk::TicketSource.sources_key_by_name
    when :priority
      TicketConstants.priority_list
    when :impact
      TicketConstants.impact_list
    when :urgency
      TicketConstants.urgency_list
    when :taskable_type
      parent_mapping_key_by_id.merge('All Parent Types': 0).invert
    when :ticket_type, :department, :group, :group_id, :agent, :owner_id
      fetch_common_value_mappings(field_type)
    end
  end

  def fetch_common_value_mappings(field_type)
    account = Account.current
    case field_type
    when :ticket_type
      account.ticket_types_from_cache.collect { |item| [item.id, item.value] }.to_h
    when :department
      account.departments.collect { |g| [g.id, g.name] }.to_h
    when :group, :group_id
      account.groups_from_cache.collect { |g| [g.id, g.name] }.to_h
    when :agent, :owner_id
      account.agents_details_from_cache.collect { |g| [g.id, g.name] }.to_h
    end
  end
end
