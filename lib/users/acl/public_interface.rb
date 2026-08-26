# frozen_string_literal: true
module Users
  module Acl
    class PublicInterface
      class << self
        def privilege?(privilege:, user: User.current, entity: nil)
          user && user.privilege?(privilege.to_sym, entity)
        end
      end
    end
  end
end
