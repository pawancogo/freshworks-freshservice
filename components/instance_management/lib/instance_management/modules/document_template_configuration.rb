# frozen_string_literal: true

module InstanceManagement
  module Modules
    class DocumentTemplateConfiguration < InstanceManagement::Core::Configuration

      def scoper
        Workspace.current.document_templates.not_deleted.includes(%i[attachment form])
      end

      def export(model)
        DocumentGenerator::TemplateBlueprint.render_as_hash(model, view: :config_export)
      end

      def import(template, api_name, model_hash, import_options = {})
        template ||= scoper.new(api_name: api_name, workspace_id: Workspace.current.display_id)
        build_attachment_attributes(model_hash, :attachment)
        build_attachment_attributes(model_hash, :pdf_attachment)
        form_params = model_hash.delete(:form)
        model_hash[:form_params] = DocumentGenerator::Services::FormImportAdapter.to_form_params(template, form_params) if Account.current.esm_doc_list_view?
        template.assign_attributes(model_hash)
        import_result(:completed , template) if template.save!
      end

    private

      def build_attachment_attributes(model_hash, attachment_type)
        attachment_hash = model_hash.delete(attachment_type)
        return if attachment_hash.blank?
        attributes_key = "#{attachment_type}_attributes".to_sym
        model_hash[attributes_key] = {
            content_remote_url: attachment_hash[:content_path],
              content_content_type: attachment_hash[:content_content_type],
              content_file_size: attachment_hash[:content_file_size],
              content_file_name: attachment_hash[:content_file_name]
          }
      end

      def construct_hyperlink(model)
        "/ws/#{model.workspace_id}/a/admin/document-templates/#{model.id}/edit"
      end

      def fallback_url(workspace_id)
        "/ws/#{workspace_id}/a/admin/document-templates"
      end
    end
  end
end
