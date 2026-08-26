# frozen_string_literal: true

class ClientWorkspaceStrategy < WorkspaceStrategy
  attr_writer :location_attributes
  store_accessor  :meta_data, %i[location_id primary_contact]
  after_initialize :set_strategy_type
  validate :validate_location
  before_create :save_location
  belongs_to :workspace, class_name: 'Client', primary_key: :display_id

  # Retrieves the location associated with the Client.
  # If the location is already set, it returns the cached location.
  # If the reference location_id is present, it finds the location by the reference ID and workspace ID.
  # If location attributes are present, it initializes a new location with the attributes and workspace ID.
  #
  # @return [Cmdb::Location, nil] the location associated with the workspace strategy or nil if not found
  def location
    return @location if @location.present?
    # Try retrieving the location by the reference ID and workspace ID
    return Cmdb::Location.find_by(id: location_id, workspace_id: workspace.display_id) if location_id.present?
    # Create a new location from the attributes for new records
    Cmdb::Location.new(@location_attributes.merge(workspace_id: workspace.display_id)) if @location_attributes.present?
  end

  # Sets the location associated with the Client.
  #
  # @param [Cmdb::Location] location the location to be associated with the Client
  def location=(location)
    @location = location
    return unless @location.new_record?

    @location[:workspace_id] = workspace.display_id
  end

  private

  # Validates the location associated with the Client.
  # If the location is not already set, it initializes a new location with the provided attributes.
  # Runs the save callbacks on the location for validating it, since it has validations on before_save callback.
  #
  # @return [Boolean] true if the location is valid or the conditions are met, false otherwise
  def validate_location
    if !new_record? && (meta_data.present? && location_id.present? && location.blank?)
      errors.add(:location_id, :invalid_location_id)
      return false
    end
    return true if (meta_data.present? && location_id.present? && location.present?) || (@location.blank? && @location_attributes.blank?)

    @location ||= Cmdb::Location.new(@location_attributes)
    # skip `validate_workspace_id` in Cmdb::Location when creating a new location associated with a client
    @location.skip_workspace_id_validation = true if new_record?
    return true if @location.valid?

    errors.add(:base, "Location: #{@location.errors.full_messages.join(', ')}")
    false
  end

  # Saves the location associated with the Client.
  # If the location is blank, invalid, or already persisted, it does nothing.
  # Otherwise, it assigns the workspace ID to the location and attempts to save it.
  # If the save fails, it raises an ActiveRecord::Rollback.
  # Finally, it sets the location_id reference in meta_data to the saved location's ID.
  #
  # @raise [ActiveRecord::Rollback] if the location save fails
  def save_location
    current_location = location
    return if current_location.blank?
    if current_location.invalid?
      errors.add(:base, "Location: #{location&.errors&.full_messages&.join(', ')}")
      raise ActiveRecord::Rollback
    end

    return if current_location.persisted?

    current_location[:workspace_id] = workspace.display_id
    unless current_location.save
      errors.add(:base, "Location: #{current_location.errors.full_messages.join(', ')}")
      raise ActiveRecord::Rollback
    end
    self.location_id = current_location.id
  end

  def set_strategy_type
    self.strategy_type ||= WorkspaceStrategy.strategy_types[:client]
  end
end
