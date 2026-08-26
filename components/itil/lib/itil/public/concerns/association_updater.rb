# frozen_string_literal: true
module Itil
  module Public
    module Concerns
      module AssociationUpdater
        extend ActiveSupport::Concern
        # This concern updates a specific column of the parent module based on associations.
        # It can be used to track and propagate changes in associated entities (e.g., problems, changes, tickets).
        #
        # - association_updated_parent_entity: The parent entity whose specific column needs to be updated.
        # - update_assoc_record_if: A condition (as a Proc or lambda) that determines whether this callback should run.
        #   This can be used to selectively trigger updates based on specific business logic.
        # - push_updated_at_to_central: A boolean flag indicating if the updates should be propagated to a central system.
        #   If true, the changes will be pushed to the central system to ensure synchronization.
        #
        # Usage Example:
        # include AssociationUpdater
        # handle_associations_updated_at parent_entity: :notable, update_when: proc { notable.is_a?(Itil::Problem) }

        included do
          cattr_accessor :association_updated_parent_entity, :update_assoc_record_if, :push_updated_at_to_central
          attr_accessor :parent_entity_changes
          after_commit :update_associated_record_updated_at, on: [:create, :update, :destroy], if: :evaluate_assoc_update_at_condition
        end

        module ClassMethods
          def handle_associations_updated_at(options = {})
            self.association_updated_parent_entity = options.fetch(:parent_entity)
            self.update_assoc_record_if = options.fetch(:update_when, true)
            self.push_updated_at_to_central = options.fetch(:push_updated_at_to_central, true)
          end
        end

        def update_associated_record_updated_at
          parent_entity_obj = safe_send(association_updated_parent_entity)
          return unless parent_entity_obj
          update_model_timestamp(parent_entity_obj)
          store_changes_in_parent_entity(parent_entity_obj)
          save_parent_entity(parent_entity_obj)
          push_parent_entity_changes_to_central if push_updated_at_to_central
        rescue => ex
          Rails.logger.tagged('Error in AssociationUpdater') {  Rails.logger.error "Error in AssociationUpdater account-> #{Account.current.id} #{ex.message} with #{ex.backtrace.join('\n')}" }
          NewRelic::Agent.notice_error(ex)
        end

        private

        def update_model_timestamp(entity)
          entity.assign_attributes(updated_at: get_updated_at)
        end

        def store_changes_in_parent_entity(entity)
          self.parent_entity_changes = entity.changes
        end

        def save_parent_entity(entity)
          entity.update_columns(updated_at: get_updated_at)
        end

        def evaluate_assoc_update_at_condition
          update_assoc_record_if.is_a?(Proc) ? instance_eval(&update_assoc_record_if) : update_assoc_record_if
        end

        def get_updated_at
          @_association_updated_at ||= Time.zone.now
        end

        def push_parent_entity_changes_to_central
        end
      end
    end
  end
end
