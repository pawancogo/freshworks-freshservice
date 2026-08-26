# frozen_string_literal: true

# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
module Portal::Services
  class PublicInterface
    def portals_name_by_id(account: Account.current)
      ::Va::ItsmPortalChoicePairs.pluck_pairs.to_h
    end
  end
end
# rubocop:enable Style/ClassAndModuleChildren, Cop/CopDisableFinder
