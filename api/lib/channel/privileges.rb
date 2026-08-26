# frozen_string_literal: true

module Channel
  # This module is used to define the privileges for a channel endpoints/mico-services.
  module Privileges
    extend self

    # This method is used to compute the privileges for a given user.
    # @param user [User] user object for which privileges are to be computed.
    # @return [Array<Hash>] array of objects containing workspace_id and privileges for a given user.
    # @example
    # Channel::Privileges.for(user) => [{workspace_id: 1, privileges: 1}, {workspace_id: 2, privileges: 1}]
    def for(user)
      privilege_for_esm_account(user)
    end

    private

    # This method should be overriden by the channel to define the privileges for a given channel.
    def privileges
      raise NotImplementedError
    end

    # This method is used to compute the privileges for a given user, ESM account.
    def privilege_for_esm_account(user)
      Account.current.workspaces_from_cache_by_display_ids.each_with_object([]) do |(workspace_id, _obj), privilege_data|
        privilege_data << {
          workspace_id: workspace_id, privileges: compute_encoded_privilege_value(user, options: { workspace_id: workspace_id })
        }
      end
    end

    # this method is used to compute the encoded privilege value for a given user.
    # @param user, options [User, Hash] user object and options {workspace_id: 1} for which privileges are to be computed.
    # @return [String] encoded privilege value for a given user.
    # @example
    # compute_encoded_privilege_value(user, options: {workspace_id: 1}) => "1"
    def compute_encoded_privilege_value(user, options: {})
      privileges.inject(0) do |sum, (privilege, mask)|
        user.privilege?(privilege, nil, options: options) ? sum + (2**mask) : sum
      end.to_s
    end
  end
end
