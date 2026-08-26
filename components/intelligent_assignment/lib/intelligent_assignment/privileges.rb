# frozen_string_literal: true

module IntelligentAssignment
  module Privileges
    extend self

    # This method is used to compute the privileges for a given user.
    # @param user, options [User, Hash] user object and options for which privileges are to be computed.
    # @return [String] encoded privilege value for a given user.
    # @example
    # for(user) => "3"
    # for(user, options: { workspace_id: 123 }) => "1"
    def for(user, options: {})
      return all_privileges if user&.system_user?

      options[:workspace_id] = Workspace.current.display_id if options.empty? && Workspace.current
      compute_encoded_privilege_value(user, options: options)
    end

    # This method is used to compute the encoded privilege value for a given user.
    # @param user, options [User, Hash] user object and options for which privileges are to be computed.
    # @return [String] encoded privilege value for a given user.
    # @example
    # compute_encoded_privilege_value(user) => "3"
    def compute_encoded_privilege_value(user, options: {})
      privileges.inject(0) do |sum, (privilege, mask)|
        user&.privilege?(privilege, nil, options: options) ? sum + (2**mask) : sum
      end.to_s
    end

    # Returns all privileges encoded value (all bits set)
    # @return [String] encoded value with all privileges enabled
    # @example
    # all_privileges => "7" (binary 111 = manage_account + edit_ticket_properties + manage_tickets)
    def all_privileges
      ((2**privileges.size) - 1).to_s
    end

    private

    def privileges
      @@privileges ||= YAML.load_file(Engine.root.join('config', 'privileges.yml'))
    end
  end
end
