# frozen_string_literal: true

module Central
  module Sync
    module Models
      class RequestedDocument < Base
        attr_reader :id, :template_id, :user_id, :owner_id, :field_name, :old_value, :new_value

        FILTER_ATTRIBUTES = {
          between: {
            created_at: 'catalog_requested_documents',
            updated_at: 'catalog_requested_documents'
          },
          equals: {
            template_id: 'catalog_requested_documents',
            user_id: 'catalog_requested_documents',
            owner_id: 'catalog_requested_documents'
          },
          in: {
            id: 'catalog_requested_documents'
          }
        }.deep_freeze

        def initialize(args)
          super(args)
          @id = args[:id]
          @template_id = args[:template_id]
          @user_id = args[:user_id]
          @owner_id = args[:owner_id]
          @field_name = args[:field_name]
          @old_value = args[:old_value]
          @new_value = args[:new_value]
        end

        private

        def association
          :catalog_requested_documents
        end

        def push_to_central_v2(entity)
          if field_name && old_value && new_value
            entity.sync_with_central({ field_name.to_sym => [old_value, new_value] }, false)
          else
            super
          end
        end
      end
    end
  end
end
