class Cmdb::LocationImportValidation
  include ActiveModel::Validations
  include ActiveModel::Validations::Callbacks

  attr_accessor :name, :contact_name, :email, :parent, :phone, :workspace_id,
                :address_line1, :city, :state, :country, :zipcode

  MAX_LENGTH_STRING = 255
  MAX_INT_VALUE = 2147483647 # MySQL INT max value

  # Field length limits configuration
  FIELD_LENGTH_LIMITS = {
    name: MAX_LENGTH_STRING,
    contact_name: -> { Cmdb::LocationConstants::MAX_NAME_LENGTH },
    phone: MAX_LENGTH_STRING,
    email: MAX_LENGTH_STRING,
    city: MAX_LENGTH_STRING,
    state: MAX_LENGTH_STRING,
    country: MAX_LENGTH_STRING,
    zipcode: MAX_LENGTH_STRING
  }.freeze

  validates :name, presence: true
  validates :email, format: AccountConstants::EMAIL_VALIDATOR, if: -> { @email }
  validate :validate_field_lengths, :validate_parent_hierarchy, :validate_parent_name, :validate_workspace_id

  def initialize(request_params)
    request_params.each_pair do |key, value|
      instance_variable_set("@#{key}", value)
    end
  end

  private

  def validate_field_lengths
    FIELD_LENGTH_LIMITS.each do |field_name, max_length|
      field_value = instance_variable_get("@#{field_name}")
      next if field_value.blank?

      limit = max_length.respond_to?(:call) ? max_length.call : max_length
      validate_field_length(field_name, field_value, limit)
    end
  end

  def validate_field_length(field_name, field_value, max_length)
    return unless field_value.length > max_length

    errors.add(field_name, :too_long,
               current_count: field_value.length,
               max_count: max_length,
               element_type: 'characters')
  end

  def validate_parent_hierarchy
    return if @parent.blank?

    parent_levels = @parent.split('/')
    errors.add(:parent, 'more_then_4_level_hierarchy_not_allowed') unless parent_levels.size < 5

    parent_levels.each do |parent_name|
      errors.add(:parent, 'parent_name_is_too_long') unless parent_name.size < MAX_LENGTH_STRING
      errors.add(:parent, 'parent_name_is_blank') if parent_name.blank?
    end
  end

  def validate_parent_name
    # Combined with validate_parent_hierarchy for efficiency
  end

  def validate_workspace_id
    return if @workspace_id.blank?

    unless @workspace_id.to_s.match?(/\A\d+\z/)
      errors.add(:workspace_id, 'must be a valid number')
      return
    end

    workspace_id_int = @workspace_id.to_i
    errors.add(:workspace_id, 'value is out of range') if workspace_id_int > MAX_INT_VALUE || workspace_id_int < 0
  end
end
