# frozen_string_literal: true

module SkillCore
  module Privileges
    extend self

    # This method is used to compute the privileges for a given user.
    # @param user, options [User, Hash] user object and options for which privileges are to be computed.
    # @return [String] encoded privilege value for a given user.
    # @example
    # for(user) => "3"
    # for(user, options: { workspace_id: 123 }) => "1"
    def for(user, options: {})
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
        user.privilege?(privilege, nil, options: options) ? sum + (2**mask) : sum
      end.to_s
    end

    private

    def privileges
      @@privileges ||= YAML.load_file(Engine.root.join('config', 'privileges.yml'))
    end
  end
end
