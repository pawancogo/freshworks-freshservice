# frozen_string_literal: true

module FormService
  module Formula
    # Methods for handling formula fields in entity models
    # Provides value retrieval, storage, and change tracking for formula fields
    #
    # Requirements for the storage model:
    #   - Must have a `formulas` JSON column (Hash)
    #   - Must track `previous_changes` for change detection
    #
    # Usage:
    #   class Catalog::RequestedItem < ApplicationRecord
    #     include FormService::Formula::ModelMethods
    #   end
    #
    module ModelMethods
      extend ActiveSupport::Concern

      # Gets formula field computed value from storage model's formulas JSON
      # @param storage_model [Object] Model with formulas JSON column (e.g., ext table)
      # @param field [Object] Formula field with #column_name method
      # @return [String, Numeric, Boolean, nil] The computed formula value
      def get_formula_value(storage_model, field)
        storage_model&.formulas&.dig(field.column_name)
      end

      # Stores formula field computed value in storage model's formulas JSON column.
      # Uses explicit reassignment (not in-place mutation) to ensure AR dirty tracking
      # detects the change, consistent with how other JSON columns (e.g., additional_data)
      # are handled on the same table.
      # @param storage_model [Object] Model with formulas JSON column
      # @param field [Object] Formula field with #column_name method
      # @param value [String, Numeric, Boolean, nil] The computed formula value
      def store_formula_field_value(storage_model, field, value)
        updated = (storage_model.formulas || {}).merge(field.column_name => value)
        storage_model.formulas = updated
      end

      # Constructs formula field changes hash from the storage model's previous_changes.
      # Returns a hash of { column_name: [old_value, new_value] } for changed formula fields.
      # Used after save — both catalog item (explicit save) and task (via autosave).
      #
      # @param storage_model [Object] Model with formulas JSON column that was just saved
      # @return [Hash] Changes hash suitable for model change tracking
      def construct_formula_model_changes(storage_model)
        return {} unless storage_model&.previous_changes&.key?(:formulas)

        old_formulas, new_formulas = storage_model.previous_changes[:formulas]
        old_formulas ||= {}
        new_formulas ||= {}

        new_formulas.each_with_object({}) do |(column_name, new_val), changes|
          old_val = old_formulas[column_name]
          changes[column_name.to_sym] = [old_val, new_val] unless old_val == new_val
        end
      end

      def formula_sync_retry_delay_at(retry_after_seconds)
        retry_after_seconds = retry_after_seconds.to_i
        if retry_after_seconds > 0
          (retry_after_seconds + rand(30..90)).seconds.from_now
        else
          rand(1..5).minutes.from_now
        end
      end
    end
  end
end
