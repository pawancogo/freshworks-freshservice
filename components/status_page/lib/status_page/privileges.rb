# frozen_string_literal: true

module StatusPage
  module Privileges
    extend self

    def for(user)
      workspace_ids = Account.current.workspaces_from_cache_by_display_ids.keys
      workspace_ids.map! do |workspace_id|
        {
          workspace_id: workspace_id, privileges: compute_encoded_privilege_value(user, options: { workspace_id: workspace_id })
        }
      end
    end

    private

    def privileges
      @@privileges ||= YAML.load_file(Engine.root.join('config', 'privileges.yml'))
    end

    def compute_encoded_privilege_value(user, options: {})
      privileges.inject(0) do |sum, (privilege, mask)|
        user.privilege?(privilege, nil, options: options) ? sum + (2**mask) : sum
      end.to_s
    end
  end
end
