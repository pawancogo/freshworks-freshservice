# frozen_string_literal: true
module Release
  module Search
    module Constants
      RELEASE_USER_WRITE = [
        { module: :releases, attribute: :requester }
      ].deep_freeze

      RELEASE_DEPARTMENT_WRITE = [
        { module: :releases, attribute: :department }
      ].deep_freeze

      RELEASE_GROUP_WRITE = [
        { module: :releases, attribute: :group }
      ].deep_freeze

      RELEASE_ASSET_WRITE = [
        { module: :releases, attribute: :asset }
      ].deep_freeze

      RELEASE_FIELD_WRITE = [
        { module: :releases }
      ].deep_freeze

      RELEASE_WORKSPACE_WRITE = [
        { module: :releases, attribute: :workspace }
      ].deep_freeze
    end
  end
end
