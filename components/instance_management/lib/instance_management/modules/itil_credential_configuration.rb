# frozen_string_literal: true

module InstanceManagement
  module Modules
    class ItilCredentialConfiguration < InstanceManagement::Core::Configuration
      def scoper
        Workspace.current.ws_itil_credentials
      end

      def export(model)
        Itil::CredentialsBlueprint.render_as_hash(model, view: :config_export)
      end

      def import(cred, api_name, model_hash, import_options = {})
        cred ||= scoper.new(api_name: api_name)
        resolve_model_hash(model_hash)
        cred.write_attribute(:credential_data, model_hash.delete(:credential_data))
        cred.assign_attributes(model_hash)
        cred.save!
        import_result(:completed, cred)
      end

      private

      def resolve_model_hash(model_hash)
        last_updated_user = resolve(:UserConfiguration, model_hash[:last_updated_by], save_partially_completed: true)
        return model_hash unless last_updated_user
        model_hash[:last_updated_by] = last_updated_user
        model_hash
      end

      def construct_hyperlink(model)
        "/ws/#{model.workspace_id}/admin/credentials"
      end

      def fallback_url(workspace_id)
        "/ws/#{workspace_id}/admin/credentials"
      end
    end
  end
end
