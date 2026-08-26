# frozen_string_literal: true

module DocumentGenerator
  module Services
    class DocumentStorageStatusUpdate < ApplicationService
      attr_accessor :document, :storage_status, :storage_meta

      def initialize(document:, storage_status:, storage_meta: {})
        self.document = document
        self.storage_status = storage_status
        self.storage_meta = storage_meta
      end

      def call
        return validation_error unless valid_params?

        document.update(storage_status:, meta: build_meta_hash)
        Result.success
      rescue StandardError => e
        Result::ErrorHandler.call(e, silent: true, context: 'DocumentStorageStatusUpdate')
      end

      private

      def valid_params?
        validate_storage_status && validate_required_fields && validate_field_types
      end

      def validate_storage_status
        unless Catalog::RequestedDocument.storage_statuses.key?(storage_status)
          add_error('Invalid storage status')
          return false
        end
        true
      end

      def validate_required_fields
        case storage_status
        when 'upload_success'
          if storage_meta[:actual_storage_path].blank?
            add_error('actual_storage_path is required for upload success')
            return false
          end
        when 'upload_failed'
          if storage_meta[:error_code].blank?
            add_error('error_code is required for upload failure')
            return false
          end
        end
        true
      end

      def validate_field_types
        if storage_meta[:error_code].present? && !storage_meta[:error_code].is_a?(String)
          add_error('error_code must be a string')
          return false
        end
        if storage_meta[:actual_storage_path].present? && !storage_meta[:actual_storage_path].is_a?(String)
          add_error('actual_storage_path must be a string')
          return false
        end
        true
      end

      def add_error(message)
        document.errors.add(:base, message)
      end

      def validation_error
        Result.error(document.errors.full_messages.join(', '))
      end

      def build_meta_hash
        (document.meta || {}).merge('storage_meta' => build_storage_meta_hash)
      end

      def build_storage_meta_hash
        case storage_status
        when 'upload_success'
          { 'actual_storage_path' => storage_meta[:actual_storage_path] }
        when 'upload_failed'
          { 'error_code' => storage_meta[:error_code] }
        end
      end
    end
  end
end
