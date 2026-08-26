# frozen_string_literal: true
#
# Temporary patch to replicate protected_attributes_continued gem's silent failure behavior
# during record creation. The gem would silently ignore save failures for .create
# (but not .create!), allowing transactions to continue even when records couldn't be saved.
#
# This allows the Rails 6 upgrade to proceed without breaking existing tests/fixtures/callbacks
# that rely on silent creation failures.
#
# WARNING: This can lead to data loss in production! Use only for migration period.
# TODO: Gradually identify and fix all places where .create failures are being ignored,
#       then remove this patch once confident all critical paths handle errors properly.

Rails.application.reloader.to_prepare do
  module ActiveRecord
    module Associations
      class CollectionAssociation
        def _create_record(attributes, raise_error = false, &block)
          unless owner.persisted?
            raise ActiveRecord::RecordNotSaved, "You cannot call create unless the parent is saved"
          end

          if attributes.is_a?(Array)
            attributes.collect { |attr| _create_record(attr, raise_error, &block) }
          else
            record = build_record(attributes, &block)
            transaction do
              add_to_target(record) do
                insert_record(record, true, raise_error) {
                  @_was_loaded = loaded?
                }
              end
            end
            record
          end
        end

        private :_create_record
      end
    end
  end
end

