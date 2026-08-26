# frozen_string_literal: true

module InstanceManagement
  module Modules
    class StateFlowConfiguration < InstanceManagement::Core::Configuration
      include ApiChangeManagementHelper
      include InstanceManagement::Modules::Concerns::StateFlowImportConcern

      def scoper
        Account.current.stateflows.visible.where(workspace_id: Workspace.current.display_id).where.not(status: StateMachine::StateFlow::STATES[:draft]).order(status: :desc)
      end

      def export(model)
        StateMachine::StateFlowBlueprint.render_as_hash(model, view: :config_export)
      end

      def import(stateflow, api_name, model_hash, import_options = {})
        stateflow ||= scoper.new(api_name: api_name)
        current_stateflow = stateflow

        raise InstanceManagement::Exceptions::ImportValidationException.new('Validation Error: Stateflow is activated in target account') if model_hash[:status].eql?(StateMachine::StateFlow::STATES[:draft]) && !current_stateflow.new_record? && !current_stateflow.draft?
        child_model_hash = model_hash.delete(:child_stateflow)
        stateflow = scoper.new(api_name: api_name)
        ActiveRecord::Base.transaction do
          child_stateflow = current_stateflow.child_stateflow
          child_stateflow&.destroy
          import_base(model_hash, stateflow, current_stateflow)
          import_draft(child_model_hash, child_stateflow, stateflow)
        end
        import_result(:completed, stateflow)
      end

      private

      def import_base(model_hash, stateflow, current_stateflow)
        resolve_columns(model_hash, :base)
        build_state_transitions(model_hash.delete(:state_transitions), stateflow)
        stateflow.assign_attributes(model_hash)
        create_im_stateflow(stateflow, current_stateflow)
      end

      def import_draft(model_hash, child_stateflow, current_stateflow)
        return if model_hash.blank?
        child_stateflow = scoper.new(name: model_hash[:name])
        resolve_columns(model_hash, :draft)
        build_state_transitions(model_hash.delete(:state_transitions), child_stateflow)
        child_stateflow.assign_attributes(model_hash)
        child_stateflow.parent_id = current_stateflow.id if current_stateflow.present?
        child_stateflow.save!
      end

      def construct_hyperlink(model)
        "/ws/#{model.workspace_id}/admin/change_management/#{model.id}"
      end

      def fallback_url(workspace_id)
        "/ws/#{workspace_id}/admin/change_management"
      end
    end
  end
end
