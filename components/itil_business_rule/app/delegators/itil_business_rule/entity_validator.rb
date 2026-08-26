# frozen_string_literal: true
module ItilBusinessRule
  class EntityValidator < BaseDelegator
    validate :module_existence, if: -> { @errors.blank? }
    validate :privilege_validation, if: -> { @errors.blank? }

    def initialize(params)
      @module_id = params[:module_id]
      @module_type = params[:module_type]
    end

    private

    def entity
      @entity ||= Shared::Services::EntityService.new(module_type: @module_type, module_id: @module_id).entity
    end

    def module_existence
      errors.add(@module_type, "not present for the module_id: #{@module_id}") if entity.nil?
    end

    def privilege_validation
      errors.add(:acces_denied, 'Privilege for the given entity is not present') unless Shared::Services::PrivilegeValidator.new(module_type: @module_type, entity: entity).privilege_present?
    end
  end
end
