# frozen_string_literal: true

module UserContactFieldsConcern
    extend ActiveSupport::Concern

    included do

      def viewable_freshid_fields
        (!Account.current.old_sandbox?) ? viewable_contact_fields.select { |cf| cf.name.in?(ContactForm::freshid_fields_constant) } : Account.current.contact_form.freshid_fields
      end

      def viewable_non_freshid_fields
        (!Account.current.old_sandbox?) ? viewable_contact_fields.reject { |cf| cf.name.in?(ContactForm::freshid_fields_constant) } : Account.current.contact_form.non_freshid_fields
      end

      def viewable_custom_contact_fields
        (!Account.current.old_sandbox?) ? viewable_contact_fields.select { |cf| cf.custom_field? } : Account.current.contact_form.custom_fields
      end

      def editable_custom_contact_fields
        (!Account.current.old_sandbox?) ? editable_contact_fields.select { |cf| cf.custom_field? } : Account.current.contact_form.custom_contact_fields
      end

      def agent_viewable_custom_fields
        (!Account.current.old_sandbox?) ? viewable_contact_fields.select { |cf| cf.custom_field? && cf.visible_in_agent_portal } : Account.current.contact_form.custom_fields.agent_visible
      end

      def agent_editable_custom_fields
        (!Account.current.old_sandbox?) ? editable_contact_fields.select { |cf| cf.custom_field? && cf.editable_in_agent_portal } : Account.current.contact_form.custom_fields.agent_editable
      end

      def agent_required_fields
        (!Account.current.old_sandbox?) ? editable_contact_fields.select { |cf| cf.required_in_agent_portal } : Account.current.contact_form.agent_portal_required_contact_fields
      end

      def agent_required_contact_fields
        viewable_contact_fields.select { |cf| cf.required_for_agent }
      end

      def viewable_custom_fields_by_type(types = [:custom_text])
        viewable_fields = (!Account.current.old_sandbox?) ? viewable_contact_fields : Account.current.contact_form.contact_fields
        return viewable_fields.select { |cf| types.include?(cf.field_type) }
      end

      def viewable_custom_dropdown_field_choices
        (!Account.current.old_sandbox?) ? viewable_custom_fields_by_type([:custom_dropdown]).map { |x| [x.name.to_sym, x.choices.map { |t| t[:value] }] }.to_h : Account.current.contact_form.custom_dropdown_field_choices
      end

      def editable_admin_required_contact_fields
        (!Account.current.old_sandbox?) ? editable_contact_fields.select { |cf| cf.required_for_admin } : Account.current.contact_form.admin_required_contact_fields
      end

      def editable_agent_required_contact_fields
        (!Account.current.old_sandbox?) ? editable_contact_fields.select { |cf| cf.required_for_agent } : Account.current.contact_form.agent_required_contact_fields
      end

      def requester_placeholder_contact_fields
        User.current.privilege?(:manage_restricted_field_group_placeholders) ? Account.current.contact_form.contact_fields_from_cache : Account.current.contact_form.public_contact_fields_from_cache
      end
    end
end
