# frozen_string_literal: true

module ServiceObjects
  module Entity
    class EntityCreate < EntityBaseService
      def initialize(args)
        super
        @entity ||= account.entities.new
      end

      def call
        ActiveRecord::Base.transaction do
          assign_attributes
          validate_record
          return entity unless entity.save

          if args.key?(:workspace_ids)
            workspace_ids = Array(args[:workspace_ids]).compact
          else
            workspace_ids = params[:workspace_ids]
          end

          if args.key?(:workspace_ids) || params.key?(:workspace_ids)
            result = ::ServiceObjects::Entity::WorkspaceEntities::Replace.call(
              entity: entity,
              workspace_ids: workspace_ids
            )
            rollback_transaction if result == false
          end

          if params[:email_domains].present?
            entity.email_domains = params[:email_domains]
            entity.save
          end

          process_entity_logo(action: :create)
          rollback_transaction if entity.errors.any?
        end

        entity
      end

      private

      def assign_attributes
        entity.assign_attributes(build_attributes)
      end

      def build_attributes
        attrs = params.slice(:name, :description, :status, :primary).compact
        attrs[:name] = attrs[:name].strip
        attrs[:created_by] = user.id
        attrs[:status] = (attrs[:status] || 'draft').to_s
        metadata = build_metadata_fields
        attrs[:metadata] = metadata if metadata.present?
        attrs
      end

      def build_metadata_fields
        {}.tap do |meta|
          meta[:language] = params[:language] if params.key?(:language)
          meta[:timezone] = params[:timezone] if params.key?(:timezone)
        end
      end
    end
  end
end
