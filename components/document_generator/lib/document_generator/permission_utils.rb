# frozen_string_literal: true

module DocumentGenerator
  module PermissionUtils
    module_function

    def can_view_document?(document, user = User.current)
      object = resolve_permission_object(document)
      can_access_from_document?(user, document.document_template, object, action_type: :view)
    end

    def can_generate_document?(document, user = User.current)
      object = resolve_permission_object(document)
      can_access_from_document?(user, document, object, action_type: :generate)
    end

    def can_delete_document?(document, user = User.current)
      can_access_from_document?(user, document.document_template, document, action_type: :delete)
    end

    def can_access_from_document?(user, document, object, action_type: :view)
      privilege = resolve_privilege(document.restricted, action_type)
      user.privilege?(privilege, object, options: { workspace_id: object.workspace_id })
    end

    def resolve_permission_object(document)
      (Account.current.esm_doc_list_view_m1? && document.status_completed?) ? document : document.requested_item.service_request
    end

    def resolve_privilege(restricted, action_type)
      if Account.current.esm_doc_list_view_m1?
        restricted ? :"#{action_type}_requested_document_restricted" : :"#{action_type}_requested_document"
      else
        restricted ? :generate_view_restricted_docs : :generate_view_docs
      end
    end
  end
end
