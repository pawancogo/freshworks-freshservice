# frozen_string_literal: true

module DocumentGenerator
  class TemplateBlueprint < ApplicationBlueprint
    view :basic do
      fields :id, :name, :description, :state, :workspace_id, :esign_app_id, :resolved_esign_app_id, :placeholders, :signature_info
      field :restricted, unless: ->(_obj, _options) { Account.current.old_sandbox? }
      fields :storage_app_id, :storage_config, :delete_documents_on_ticket_delete

      field :first_service_item, if: ->(_obj, _options) {
        _options.key?(:first_service_item)
      } do |_obj, options|
        item = options[:first_service_item][_obj.id]
        item ? Catalog::ItemBlueprint.render_as_hash(item, view: :minimal) : nil
      end

      field :service_items_count, if: ->(_obj, _options) {
        _options.key?(:service_items_count)
      } do |_obj, options|
        options[:service_items_count].fetch(_obj.id, 0)
      end
    end

    view :central_skeleton do
      include_view :basic
      fields :configs
      excludes :placeholders, :signature_info
    end

    view :basic_with_layout do
      include_view :basic
      fields :page_layout, :coordinate_system
    end

    view :show do
      include_view :basic_with_layout
      field(:sr_linked) { |document_template| document_template.catalog_items.present? }
      association :attachment, blueprint: Helpdesk::AttachmentBlueprint, view: :private_api
      association :pdf_attachment, blueprint: Helpdesk::AttachmentBlueprint, view: :private_api
      association :form, blueprint: DocumentGenerator::DocumentTemplateFormBlueprint, view: :private_api
    end

    view :summary do
      fields :id, :name, :workspace_id
    end

    view :auto_suggest do
      fields :id, :name, :deleted
      association :workspace, blueprint: WorkspaceBlueprint, view: :autocomplete
    end

    view :config_export do
      fields :name, :description, :state, :placeholders
      field :restricted, unless: ->(_obj, _options) { Account.current.old_sandbox? }
      association :attachment, blueprint: Helpdesk::AttachmentBlueprint, view: :export
      association :pdf_attachment, blueprint: Helpdesk::AttachmentBlueprint, view: :export, if: ->(obj, _options) { obj.pdf_attachment.present? }
      association :form, blueprint: DocumentGenerator::DocumentTemplateFormBlueprint, view: :config_export
    end

    view :sign_positions do
      fields 'x', 'y', 'page', 'width', 'height'
      field 'order', name: 'signer'
    end
  end
end
