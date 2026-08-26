# frozen_string_literal: true
module Support
  module V2
    class BootstrapController < BaseController
      include ::Mobile::Controllers::MobileLoginDetail
      include ::Mobile::Controllers::JwsHelper
      include ContactFieldsConcern

      BOOTSTRAP_PORTAL_JSON_OPTIONS = {
        only: [:id, :name, :portal_url],
        methods: [:portal_requester_search]
      }.freeze

      before_action :access_denied, only: :requester_fields, unless: :is_native_mobile?

      def me
        render_response(payload: construct_mobile_config)
      end

      def account
        account_information = current_account.as_config_json
        account_information.merge!(account_additional_information)
        filter_account_portals_for_current_user!(account_information) if current_account.multiple_portals_itsm_enabled?
        account_information[:custom_translations] = CustomTranslate.module_names_for_mobile
        account_information[:config_meta] = config_meta
        render_response(payload: account_information)
      end

      def requester_fields
        contact_fields = contact_fields_list
        render_response(payload: contact_fields)
      end

      private

      def construct_mobile_config
        store_details_for_app_user(current_user)
        attestation = (request.headers['jws-token'] && request.headers['HTTP_HOST']) ? verify_jwt_tokens(request.headers['jws-token'], request.headers['HTTP_HOST']) : {}
        { user: user_details, attestation: attestation }
      end

      def user_details
        details = UserBlueprint.render_as_json(current_user, {view: :bootstrap_api})
        details['group_ids'] = current_user.agent? ? current_user.group_ids : current_user.requester_group_ids
        details['department_ids'] = current_user.department_ids
        details['iris_jwt_token'] = current_user.iris_jwt_token
        if current_user.agent?
          details['role_ids'] = current_user.role_ids
          details['workspace_ids'] = current_user.workspace_ids
        end
        details
      end

      def config_meta
        { iris_notification_url: IrisNotificationsConfig['host'] }
      end

      def account_additional_information
        account_information = {}
        asset_attachment_properties = {
          is_attach_ci_visible: Helpdesk::TicketField.is_attach_ci_visible?(current_account),
          portal_ci_search_enabled: Helpdesk::TicketField.portal_ci_search_enabled?(current_account)
        }
        account_information[:asset] = asset_attachment_properties
        account_information[:workspaces] = WorkspaceBlueprint.render_as_hash(workspaces_for_support_bootstrap_account, view: :private_api)
        extensions = current_account.whitelisted_attachment_extensions
        extensions << '' if current_account.allow_empty_extension?
        account_information[:attachment_extension_config] = {
          extensions: extensions,
          allow_empty_extension: current_account.allow_empty_extension?
        }
        account_information
      end

      def workspaces_for_support_bootstrap_account
        workspaces = current_account.workspaces_from_cache
        return workspaces unless current_account.multiple_portals_itsm_enabled?
        allowed_display_ids = WorkspaceStrategies::Helpers::Portal.fetch(
          'restrict_workspace_ids_to_portal', workspaces.map(&:display_id)
        )
        Array(workspaces).select { |ws| allowed_display_ids.include?(ws.display_id) }
      end

      # ITSM multiple portals (multiple_portals_itsm feature included, not legacy/new MSP): current_user.portals only.
      def filter_account_portals_for_current_user!(account_information)
        account_payload = account_information['account'] || account_information[:account]
        return if account_payload.blank? || current_user.blank?
        accessible = current_user.portals.order(:id).to_a
        account_payload['portals'] = accessible.map { |portal| portal.serializable_hash(BOOTSTRAP_PORTAL_JSON_OPTIONS) }
      end
    end
  end
end
