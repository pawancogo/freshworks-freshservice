# frozen_string_literal: true

module Ams
  module Privileges
    extend self

    def for(user)
      privilege_for_esm_account(user)
    end

    private

    def privileges
      @@privileges ||= YAML.load_file(Engine.root.join('config', 'ams_privileges.yml'))
    end

    def privilege_for_esm_account(user)
      Account.current.workspaces_from_cache_by_display_ids.map do |workspace_id, _workspace|
        {
          workspace_id: workspace_id, privileges: compute_encoded_privilege_value(user, options: { workspace_id: workspace_id })
        }
      end
    end

    def compute_encoded_privilege_value(user, options: nil)
      privileges.inject(0) do |sum, (privilege, mask)|
        user.privilege?(privilege, nil, options: options) ? sum + (2**mask) : sum
      end.to_s
    end
  end
end
