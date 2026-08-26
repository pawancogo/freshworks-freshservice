# frozen_string_literal: true

class Software::ApplicationUsageValidation < ApiValidation
  attr_accessor :overview, :graph_data, :key, :value, :name, :description, :type, :data, :metric, :usage, :has_error

  # overview validation
  validates :key, :value, required: true, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }, if: -> { !(usage.eql? 'graph') }

  # graph data validation
  validates :name, :data, :type, required: true, if: -> { usage.eql? 'graph' }
  validates :name, :description, :metric, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short}
  validates :type, data_type: { rules: String }
  validate :validate_data_hash
  
  validate :check_type, if: -> { usage.eql? 'graph' }
  validate :check_data_field, if: -> { (usage.eql? 'graph') && (data.present?) && (type == Cmdb::Application::GRAPH_TYPES[1].to_s ) }

  def initialize(line_item, item_type, item = nil, allow_string_param = true)
    @overview_item = item_type.eql? :overview
    @error_options = {}
    errors.add(item_type, :datatype_mismatch, expected_data_type: 'key/value pair') and return unless ParamsHelper.hash_like?(line_item)
    permitted_fields = @overview_item ? Software::ApplicationConstants::OVERVIEW_FIELDS : Software::ApplicationConstants::GRAPH_FIELDS
    errors.add(item_type, :unpermitted_fields, permitted_fields: permitted_fields.join(', ')) and return if (line_item.keys - permitted_fields).present?
    super(line_item, item, allow_string_param)
  end

  def check_type
    # accepting only line graph type for now.
    errors.add(:type, :invalid_graph_type) if type != Cmdb::Application::GRAPH_TYPES[1].to_s
  end

  def check_data_field
    return if errors[:data].present?
    errors.add(:data, :missing_graph_data) and return if data.length == 1 && data[0] != -1
    errors.add(:data, :invalid_graph_data) if data[0] != -1 && data[1] == -1
  end

  def validate_data_hash
    return if data.blank?
    data_hash_validator = Software::ApplicationUsageDataHashValidation.new({ data: data }, @nested_data)
    return if data_hash_validator.valid?
    errors.merge!(data_hash_validator.errors)
  end
end
