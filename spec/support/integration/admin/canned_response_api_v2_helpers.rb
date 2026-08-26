# frozen_string_literal: true

module Integration
  module Admin
    # Agent API helpers + constants for spec/integration/admin/canned_response_api_v2_spec.rb.
    # Model CRUD for canned responses lives in CannedResponsesCrudHelpers (included by the spec).
    module CannedResponseApiV2Helpers
      ACCEPT_JSON = {
        'Content-Type' => 'application/json',
        'ACCEPT'       => 'application/json'
      }.freeze

      CR_TITLE_1 = 'canned responses 1'
      CR_TITLE_2 = 'canned responses 2'
      CR_TITLE_3 = 'canned responses 3'
      CR_TITLE_4 = 'canned responses 4'
      CR_TITLE_5 = 'canned responses 5'
      CR_TITLE_HARDWARE_TEAM = 'I have access to responses visible to hardware team'
      FOLDER_PERSONAL = 'Personal'
      FOLDER_GENERAL  = 'General'
      TYPE_CUSTOM     = 'Custom'
      TYPE_PERSONAL   = 'Personal'
      TYPE_GENERAL    = 'General'
      API_FOLDERS_PATH   = '/api/v2/canned_response_folders'
      API_RESPONSES_PATH = '/api/v2/canned_responses'

      def load_user_from_agent_api_response(parsed, acct)
        raise FixtureError, "Agent creation failed (HTTP #{response.status})" unless parsed.is_a?(Hash) && parsed['agent']

        h = parsed['agent'].with_indifferent_access
        Sharding.select_shard_of(acct.id) do
          Sharding.run_on_primary do
            find_user_matching_agent_payload(h, acct) || User.find_by!(email: h[:email], account_id: acct.id)
          end
        end
      end

      def find_user_matching_agent_payload(agent_hash, acct)
        %i[id user_id].each do |key|
          next if agent_hash[key].blank?

          found = User.find_by(id: agent_hash[key], account_id: acct.id)
          return found if found
        end

        nested_id = agent_hash.dig(:user, :id)
        User.find_by(id: nested_id, account_id: acct.id) if nested_id.present?
      end

      def activate_agent_after_create!(email:, first_name:, role:, cookie_headers:, account:)
        result = create_agent(
          email: email,
          first_name: first_name,
          roles: [{ role_id: role['id'], assignment_scope: 'entire_helpdesk' }],
          headers: cookie_headers
        )
        raise FixtureError, "Agent creation failed (#{response.status}): #{response.body}" unless result.is_a?(Hash) && result['agent']

        user = load_user_from_agent_api_response(result, account)
        user.update_column(:active, true)
        user
      end
    end
  end
end
