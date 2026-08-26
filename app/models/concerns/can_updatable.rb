# frozen_string_literal: true

# CanUpdatable module provides column-level update control based on source tracking.
#
# IMPORTANT: For separate entity tracking, the association MUST have autosave: true
# to ensure the entity and tracking data are saved in ONE transaction.
#
# Example:
#   In ITTask model:
#   has_one :itil_task_additional_data, autosave: true
#
#   # Default: No key specified defaults to 'tracking'
#   can_update entity: :itil_task_additional_data,
#              json_column: 'additional_data',  # Creates: { tracking: { ... } }
#              columns: [:owner_id]
#
#   # Custom key:
#   can_update entity: :itil_task_additional_data,
#              json_column: 'additional_data.key',  # Creates: { key: { ... } }
#              columns: [:owner_id]
#
#   # Deep nesting:
#   can_update entity: :itil_task_additional_data,
#              json_column: 'additional_data.tracking_data.key',  # Creates: { tracking_data: { key: { ... } } }
#              columns: [:owner_id]
#
module CanUpdatable
  extend ActiveSupport::Concern

  included do
    attr_accessor :source
  end

  class_methods do
    def can_update(options = {})
      json_column_path = options[:json_column] || :updatable
      json_column_path = json_column_path.to_s

      # Parse dot notation: 'additional_data.tracking_data.key' => column: 'additional_data', key: ['tracking_data', 'key']
      # First part is column name, rest is nested key path
      # If no key specified, defaults to ['tracking']
      parts = json_column_path.split('.')
      actual_column = parts[0]
      key_path = if parts.length > 1
        parts[1..-1]
      else
        ['tracking_data']  # Default key when not specified
      end

      @updatable_options = {
        entity: options[:entity],
        json_column: actual_column.to_sym,
        key: key_path,
        columns: Array(options[:columns]),
        rule: options[:rule]
      }

      validate_json_column_exists

      # Register callbacks with optional if condition
      if_condition = options[:if]
      validate :validate_can_update, if: if_condition
      before_update :update_updatable, if: if_condition
    end

    def validate_json_column_exists
      entity_name = updatable_options[:entity]
      json_column = updatable_options[:json_column]

      if entity_name.present?
        # Entity passed: validate entity table and column
        return unless table_exists? && reflect_on_association(entity_name)

        entity_class = reflect_on_association(entity_name).klass
        raise ArgumentError, "Table '#{entity_class.table_name}' or column '#{json_column}' missing" unless entity_class.table_exists? && entity_class.column_names.include?(json_column.to_s)
      else
        # No entity: validate self table and column
        raise ArgumentError, "Table '#{table_name}' or column '#{json_column}' missing" unless table_exists? && column_names.include?(json_column.to_s)
      end
    end

    def updatable_options
      @updatable_options ||= {
        entity: nil,
        json_column: :updatable,
        key: ['tracking_data'],  # Default key
        columns: [],
        rule: nil
      }
    end

    def default_updatable_rules
      {
        none: [:any],
        manual: [:manual],
        mapped: [:any]
      }
    end
  end

  def updatable_rule
    self.class.default_updatable_rules
  end

  def get_tracking_data
    options = self.class.updatable_options
    entity_record = options[:entity].present? ? send(options[:entity]) : self
    return {} unless entity_record

    json_data = entity_record.send(options[:json_column])
    return {} unless json_data.is_a?(Hash)

    json_data.dig(*options[:key]) || {}
  end

  private

  def validate_can_update
    return true unless should_validate_update?

    options = self.class.updatable_options
    updatable_columns_changed = changed & options[:columns].map(&:to_s)
    return true if updatable_columns_changed.blank?

    validate_column_updates(updatable_columns_changed, options)
    errors.blank?
  end

  def should_validate_update?
    persisted? && source.present? && self.class.updatable_options[:columns].present?
  end

  def validate_column_updates(columns, options)
    rules = get_updatable_rules
    json_column_data = fetch_json_column_data(options)

    columns.each do |column|
      validate_column_source_transition(column, json_column_data, rules)
    end
  end

  def validate_column_source_transition(column, json_column_data, rules)
    tracking_key = "tracking_#{column}"
    current_state = json_column_data[tracking_key]&.to_sym || :none
    allowed_sources = rules[current_state] || []

    return if allowed_sources.include?(:any) || allowed_sources.include?(source.to_sym)

    errors.add(
      column.to_sym,
      "cannot be updated: transitioning from '#{current_state}' source to '#{source}' source is not allowed. " \
      "Allowed sources for '#{current_state}' state: #{allowed_sources.join(', ')}"
    )
  end

  def get_updatable_rules
    rule_option = self.class.updatable_options[:rule]

    if rule_option.is_a?(Symbol)
      respond_to?(rule_option, true) ? send(rule_option) : updatable_rule
    elsif rule_option.is_a?(Hash)
      rule_option
    else
      updatable_rule
    end
  end

  def fetch_json_column_data(options)
    entity_record = options[:entity].present? ? send(options[:entity]) : self
    return {} unless entity_record

    json_data = entity_record.send(options[:json_column])
    return {} unless json_data.is_a?(Hash)

    # Use dig to access nested data
    json_data.dig(*options[:key]) || {}
  end

  def update_updatable
    return if source.blank?

    options = self.class.updatable_options
    return if options[:columns].blank?

    entity_record = options[:entity].present? ? get_or_build_entity(options[:entity]) : self
    return unless entity_record

    tracking_updates = build_tracking_updates(options)
    return if tracking_updates.blank?

    update_json_tracking_data(entity_record, options, tracking_updates)
  end

  def build_tracking_updates(options)
    tracking_updates = {}
    options[:columns].each do |column|
      tracking_updates["tracking_#{column}"] = source.to_s if send("#{column}_changed?")
    end
    tracking_updates
  end

  def update_json_tracking_data(entity_record, options, tracking_updates)
    json_data = entity_record.send(options[:json_column]) || {}
    json_data = {} unless json_data.is_a?(Hash)

    # Navigate to the nested location and update
    current_level = navigate_to_parent_level(json_data, options[:key])

    # Update the final level
    final_key = options[:key].last
    tracking_data = current_level[final_key] || {}
    tracking_data.merge!(tracking_updates)
    current_level[final_key] = tracking_data

    # Set the updated JSON - Rails will handle the merge intelligently with JSONB
    entity_record.send("#{options[:json_column]}=", json_data)
  end

  def navigate_to_parent_level(json_data, key_path)
    current_level = json_data
    # Navigate to parent of the target location, creating missing levels
    key_path[0..-2].each do |k|
      current_level[k] ||= {}
      current_level = current_level[k]
    end
    current_level
  end

  def get_or_build_entity(entity_name)
    entity_record = send(entity_name)
    return entity_record if entity_record.present?

    # Build the entity - it needs account_id if the association table has it
    new_entity = send("build_#{entity_name}")
    new_entity
  end
end
