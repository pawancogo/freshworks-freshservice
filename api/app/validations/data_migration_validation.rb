# frozen_string_literal: true
class DataMigrationValidation
  def self.call(params)
    const_get(params[:action].classify).new(params)
  end

  module ModuleValidation
    extend ActiveSupport::Concern

    included do
      attr_accessor :module
      validates :module, inclusion: { in: DataMigrationConstants::SUPPORTED_MODULES, message: 'Module type not supported' }
    end
  end

  class Validate < ApiValidation
    include ModuleValidation
    attr_accessor :source_workspace_id, :target_workspace_id, :filter, :triggered_at
    validates :source_workspace_id, :target_workspace_id, data_type: {rules: Integer, allow_nil: false}, presence: true
    validates :triggered_at, :filter, presence: true
    validate :source_target_params

    private

    def source_target_params
      errors.add(:workspace_id, 'Source and Target workspace cannot be the same') if source_workspace_id == target_workspace_id
    end
  end

  class TriggerMigration < ApiValidation
    include ModuleValidation
    attr_accessor :source_workspace_id, :target_workspace_id, :count, :triggered_at, :filter
    validates :source_workspace_id, :target_workspace_id, :count, data_type: {rules: Integer, allow_nil: false}, presence: true
    validates :triggered_at, :filter, presence: true
    validate :source_target_params

    private

    def source_target_params
      errors.add(:workspace_id, 'Source and Target workspace cannot be the same') if source_workspace_id == target_workspace_id
    end
  end

  class FilterCondition < ApiValidation
    include ModuleValidation
    attr_accessor :source_workspace_id, :target_workspace_id, :conditions, :filter

    validates :source_workspace_id, :target_workspace_id, :module, :filter, presence: true
    validates :source_workspace_id, :target_workspace_id, numericality: { only_integer: true }

    validate :validate_source_workspace
    validate :validate_target_workspace
    validate :validate_conditions_length

    private

    def validate_source_workspace
      errors.add(:source_workspace_id, 'invalidate_source_workspace_not_present') unless valid_workspace_id?(source_workspace_id)
    end

    def validate_target_workspace
      errors.add(:target_workspace_id, 'invalidate_target_workspace_not_present') unless valid_workspace_id?(target_workspace_id)
    end

    def valid_workspace_id?(workspace_id)
      Workspace.exists?(display_id: workspace_id)
    end

    def validate_conditions_length
      return if conditions.blank?
      total_length = 0
      conditions.each do |condition|
        values = Array.wrap(condition['value'])
        values.each do |value|
          value = value.to_unsafe_h if value.is_a?(ActionController::Parameters)
          total_length = verify_condition_length(total_length, value)
          errors.add(:conditions, 'Conditions length should not exceed 2000 characters') and return if total_length > DataMigrationConstants::CONDITION_LENGTH_LIMIT
        end
      end
    end

    def verify_condition_length(total_length, value)
      case value
      when String
        total_length += value.length
      when Hash
        if value.key?('from') && value.key?('to')
          total_length += value['from'].to_s.length + value['to'].to_s.length
        elsif value.key?('value')
          total_length += value['value'].to_s.length
        end
      else
        total_length += value.to_s.length
      end
      total_length
    end
  end

  class FilterModuleField < ApiValidation
    include ModuleValidation
  end
end
