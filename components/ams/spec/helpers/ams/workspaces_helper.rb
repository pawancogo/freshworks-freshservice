# frozen_string_literal: true

module Ams
  module WorkspacesHelper
    def workspace_data(workspace_id)
      @workspace_data = OpenStruct.new.tap do |hash|
        hash.body = {
          account: {
            id: rand(1..10),
            secret: SecureRandom.hex(140),
            url: SecureRandom.hex(140),
          },
          workspace_id: workspace_id
        }.to_json
      end
    end
  end
end
