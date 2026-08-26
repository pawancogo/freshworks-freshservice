# frozen_string_literal: true

module ServiceObjects
  module Entity
    class EntityUpdate < EntityBaseService
      def initialize(args)
        super
        raise ArgumentError, 'entity is required' unless entity
      end

      def call
        ActiveRecord::Base.transaction do
          update_entity_in_transaction
        end

        entity
      rescue => _e
        # Preserve controller contract: return entity with errors if possible.
        entity.errors.add(:base, :invalid) if entity&.errors&.empty?
        entity
      end

      private

      def update_entity_in_transaction
        entity.assign_attributes(build_attributes)
        replace_workspaces
        assign_email_domains
        process_entity_logo(action: :update)
        validate_record
        entity.save!
      end

      def replace_workspaces
        return unless params.key?(:workspace_ids) || args.key?(:workspace_ids)

        workspace_ids = args.key?(:workspace_ids) ? Array(args[:workspace_ids]).compact : params[:workspace_ids]
        result = ::ServiceObjects::Entity::WorkspaceEntities::Replace.call(
          entity: entity,
          workspace_ids: workspace_ids
        )
        rollback_transaction if result == false
        # Replace mutates join rows directly; clear preloaded association (e.g. from includes) so
        # subscribed_workspace_ids / blueprint JSON reflects the DB.
        entity.workspace_entities.reload if result
      end

      def assign_email_domains
        return unless params.key?(:email_domains) || args.key?(:email_domains)

        entity.email_domains = args.key?(:email_domains) ? args[:email_domains] : params[:email_domains]
      end

      def build_attributes
        merged_metadata = (entity.metadata || {}).merge(build_metadata_fields)
        params.slice(:name, :description, :status, :primary).compact.tap do |attrs|
          attrs[:name] = attrs[:name].strip if attrs.key?(:name)
          attrs[:metadata] = merged_metadata
          attrs.delete(:metadata) if attrs[:metadata].blank?
          attrs
        end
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
