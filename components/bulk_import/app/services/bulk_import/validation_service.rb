# frozen_string_literal: true

module BulkImport
  class ValidationService < ApplicationService
    Result = Struct.new(:success?, :errors, :payload_data, :total_records, :entity_type)

    def initialize(payload:, entity_type:)
      @raw_payload = payload
      @entity_type = entity_type
      @errors = []
    end

    def call
      parse_json_payload
      validate_payload_structure
      validate_record_count if @payload_data
      validate_entity_type

      if errors.any?
        ::Rails.logger.warn "BulkImport::ValidationService failed: entity_type=#{@entity_type} error_count=#{errors.size} errors=[#{errors.map { |e| e[:code] }.join(', ')}]"
        Result.new(false, errors, nil, 0, @entity_type)
      else
        ::Rails.logger.info "BulkImport::ValidationService succeeded: entity_type=#{@entity_type} total_records=#{@total_records}"
        Result.new(true, [], @payload_data, @total_records, @entity_type)
      end
    end

    private

    attr_reader :raw_payload, :entity_type, :errors

    def parse_json_payload
      begin
        @payload_data = ::JSON.parse(@raw_payload)
      rescue ::JSON::ParserError
        # JSON parsing errors will be caught by validate_payload_structure
        # when @payload_data is nil
        @payload_data = nil
      end
    end

    def validate_payload_structure
      return if validate_json_format
      return if validate_payload_hash_structure
      return if validate_records_array
      return if validate_records_not_empty

      @total_records = @payload_data['records'].size
      # Update payload_data to point to the records array for backward compatibility with processors
      @payload_data = @payload_data['records']
    end

    def validate_json_format
      return false if @payload_data

      errors << {
        code: 'invalid_json',
        message: 'Invalid JSON format'
      }
      true
    end

    def validate_payload_hash_structure
      return false if @payload_data.is_a?(Hash) && @payload_data.key?('records')

      errors << {
        code: 'invalid_structure',
        message: 'Payload must be an object with "records" key containing an array of objects'
      }
      true
    end

    def validate_records_array
      records = @payload_data['records']
      return false if records.is_a?(Array)

      errors << {
        code: 'invalid_records_structure',
        message: '"records" must be an array of objects'
      }
      true
    end

    def validate_records_not_empty
      records = @payload_data['records']
      return false unless records.empty?

      errors << {
        code: 'empty_records',
        message: '"records" array cannot be empty'
      }
      true
    end

    def validate_record_count
      return unless @total_records # Skip validation if total_records is not set

      max_payload_items = ::BULK_IMPORT_CONFIG[:max_payload_items].to_i
      return unless @total_records > max_payload_items

      errors << {
        code: 'too_many_records',
        message: "Number of items in the JSON should be less than or equal to #{max_payload_items}"
      }
    end

    def validate_entity_type
      return if ::BulkImportJob.entity_types.key?(@entity_type.to_s)

      errors << {
        code: 'invalid_entity_type',
        message: "Invalid entity type: #{@entity_type}. Supported types: #{::BulkImportJob.entity_types.keys.join(', ')}"
      }
    end
  end
end
