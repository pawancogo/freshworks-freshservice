# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module Contact
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      ALLOWED_KEYS = %i[additional_permit_keys tags_filter_url populate_workspace_privileges make_agent_permit_keys import_fields field_labels validate_email_domain import_worker].freeze

      private

      def import_fields
        [{
          name: 'deleted',
          label: I18n.t('itil.requester_import.deleted'),
          required: false,
        }]
      end

      def allowed_keys
        ALLOWED_KEYS
      end

      def itsm_additional_permit_keys
        @itsm_additional_permit_keys ||= [].freeze
      end

      def msp_additional_permit_keys
        @msp_additional_permit_keys ||= [:belongs_to_workspace_ids, :tags, :target_workspace_id].freeze
      end

      def msp_tags_filter_url
        ''
      end

      def itsm_tags_filter_url
        '/itil/requesters/filter/all?tag=%{tag_id}'
      end

      # TODO: This change can be cleaned up when we complete the migration script for all existing users to have an entry in `workspace_users` table.
      # Once that is done, we can remove this and keep a common logic for both ITSM and MSP customers.
      def itsm_populate_workspace_privileges(user, save_privilege = false)
        return if user.customer_privileges_unchanged?

        # ESM_TODO: at few instances the account.global_workspace_from_cache returns nil as the class variable is not cleared properly. Need to address this during cleanup
        global_workspace = Account.current.workspaces.find_by(display_id: ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        return unless global_workspace

        # make_agent - in case if the requester is assigned privileges like projects / department tickets access,
        # workspace_privs might exist, hence adding a exists check before building.
        workspace_privilege = user.workspace_privileges.find_or_initialize_by(workspace_id: global_workspace.display_id) do |privilege|
          privilege.skip_clear_filters_cache_callback = user.id.nil?
        end
        workspace_privilege.save if save_privilege
      end

      def msp_populate_workspace_privileges(user, save_privilege = false)
        return if user.workspace_privileges_unchanged?

        workspace_ids = user.workspace_users.map(&:workspace_id)
        Array(workspace_ids).each do |workspace_id|
          workspace_privilege = user.workspace_privileges.find_or_initialize_by(workspace_id: workspace_id) do |privilege|
            privilege.skip_clear_filters_cache_callback = user.id.nil?
          end
          workspace_privilege.save if save_privilege
        end
      end

      def msp_make_agent_permit_keys
        @msp_make_agent_permit_keys ||= %w(occasional workspace_id).freeze
      end

      def itsm_make_agent_permit_keys
        @itsm_make_agent_permit_keys ||= nil
      end

      def itsm_import_fields
        import_fields
      end

      def msp_import_fields
        [{
          name: 'workspace_id',
          label: I18n.t('contact_import.workspace_id'),
          required: true,
         }] + import_fields
      end

      def itsm_field_labels(field)
        field.label
      end

      def msp_field_labels(field)
        field.label.eql?('Mark as VIP') ? field.label : field.label.downcase.capitalize
      end

      def msp_validate_email_domain
        true
      end

      def itsm_validate_email_domain
        false
      end

      def itsm_import_worker
        Import::Customers::Requester
      end

      def msp_import_worker
        Import::Customers::ClientContact
      end
    end
  end
end
