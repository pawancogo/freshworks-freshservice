# frozen_string_literal: true

module Channel
  module Iam
    class JourneyServiceAuthenticator < BaseAuthenticator
      include CompressionUtil

      JOURNEY = 'Journey'

      class << self
        def path_feature_mapping
          @path_feature_mapping ||= {
            'default' => [:journeys]
          }.freeze
        end
      end

      def guest_api?
        path.start_with?('/support/v1/guests')
      end

      def needs_portal_from_request_host?
        current_account.esm_multiple_portals_itsm? && support_portal_request?
      end

      private

      PEM_FILE_PATH = Rails.root.join('config/cert/journey-private.pem')

      def load_rsa_key_source
        if Rails.env.test?
          OpenSSL::PKey::RSA.new(2048)
        else
          OpenSSL::PKey::RSA.new(File.read(PEM_FILE_PATH))
        end
      end

      def build_channel_headers
        {
          'x-fwi-client-id' => 'freshservice',
          'accept' => 'application/json',
          'X-Request-Id' => Thread.current[:message_uuid],
          'X-Forwarded-For' => Thread.current[:client_ip],
          'x-fw-original-domain' => Account.current.full_domain
        }.merge(build_headers)
      end

      def build_iam_jwt
        headers = { kid: 'authz1' }
        JWT.encode(payload, load_rsa_key_source, 'RS256', headers)
      end

      def payload
        payload = {
          iss: 'fs-iam-service',
          exp: (Time.now.to_i + AuthHelper.token_expiry_time),
          iat: Time.zone.now.to_i,
          privileges: current_user ? construct_jrn_privilege(current_user) : nil,
          user_id: current_user&.id&.to_s || '0',
          account_id: current_account.id.to_s,
          account_domain: current_account.full_domain,
          org_id: current_account.organisation.id,
          account: {
            id: current_account.id,
            dmn: current_account.full_domain,
            org_dmn: current_account.organisation.domain,
            org_id: current_account.organisation.id,
            tz: current_account.time_zone,
            tf: current_account.time_format,
            lang: current_account.language,
            jry_ftrs: current_account.feature_from_cache.select { |a| a.to_s.start_with?('journeys') }.keys,
            is_sbx: current_account.is_sandbox? || current_account.cloned_account?,
            df: current_account.date_format,
            erm_ftrs: current_account.get_journey_erm_flags,
            can_populate_instance_config: current_account.can_populate_instance_configuration?(JOURNEY),
            res_grps: restricted_group_ids
          }
        }
        user = current_user || current_account.system_user_from_cache
        payload[:user] = {
          id: user.id,
          name: user.name,
          email: user.email,
          ws_ids: user.workspace_ids,
          req_grp_ids: user.requester_group_ids,
          agt_grp_ids: user.group_ids,
          tz: user.time_zone,
          tf: user.time_format,
          lang: user.language,
          avtr_url: user.avatar_url,
          hd_agt: user.agent?,
          adm: user.privilege?(:admin_tasks),
          usr_role: user.user_role,
          ws_prv: user.jrny_workspace_privileges,
          portal_ws_ids: portal_scoped_workspace_ids(user)
        }
        payload
      end

      def construct_jrn_privilege(user)
        privileges.inject(0) do |sum, (privilege, mask)|
          user.privilege?(privilege, nil, options: {}) ? sum + (2**mask) : sum
        end.to_s
      end

      def privileges
        @@privileges ||= YAML.load_file(Rails.root.join('config/journey_service_privileges.yml'))
      end

      # Returns compressed Base64-encoded restricted group IDs from cache
      # Consumer should decode: Base64.decode -> Zlib.inflate -> JSON.parse
      def restricted_group_ids
        compress_ids(current_account.restricted_group_ids_from_cache)
      end

      def portal_scoped_workspace_ids(user)
        return nil unless support_portal_request? && current_account.esm_multiple_portals_itsm?

        portal = WorkspaceStrategies::Helpers::Portal.fetch(:default_portal)
        return nil unless portal

        user_ws_ids = user&.workspace_ids || []
        portal_ws_ids = portal.portal_scoped_workspace_display_ids

        if user&.agent?
          (portal_ws_ids & user_ws_ids).presence
        else
          portal_ws_ids
        end
      end

      def support_portal_request?
        path&.start_with?('/support/')
      end
    end
  end
end

# Channel::Iam::JourneyServiceAuthenticator.new.send(:payload)
