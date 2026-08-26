# frozen_string_literal: true

module IntelligentAssignment
  class EntityWorkspaceValidator
    ALLOWED_ENTITY_TYPES = [Helpdesk::Ticket].freeze
    ALLOWED_BLUEPRINT_TYPE = [Ticket::TicketBlueprint].freeze

    attr_reader :workspace, :entity, :preview, :blueprint, :errors

    def initialize(workspace:, entity:, preview: nil, blueprint: nil)
      @workspace = workspace
      @entity = entity
      @preview = preview
      @blueprint = blueprint
      @errors = []
    end

    def valid?
      validate_parameter_types
      errors.empty?
    end

    def validate!
      return if valid?
      raise ArgumentError, "Validation failed: #{errors.join(', ')}"

    end

    private

    def validate_parameter_types
      validate_workspace_type
      validate_entity_type
      validate_preview_type if @preview
      validate_blueprint_type if @blueprint
    end

    def validate_workspace_type
      return if workspace.is_a?(Workspace)
      errors << 'Workspace must be an instance of Workspace class'
      return

    end

    def validate_entity_type
      return if ALLOWED_ENTITY_TYPES.any? { |type| entity.is_a?(type) }
      allowed_types = ALLOWED_ENTITY_TYPES.map(&:name).join(' or ')
      errors << "Entity must be an instance of #{allowed_types} class"
      return

    end

    def validate_preview_type
      return if [true, false].include?(preview)
      errors << 'Preview must be a boolean value'

    end

    def validate_blueprint_type
      return if ALLOWED_BLUEPRINT_TYPE.include?(blueprint)
      errors << "Blueprint must be a valid #{ALLOWED_BLUEPRINT_TYPE} with render_as_hash method"

    end
  end
end
