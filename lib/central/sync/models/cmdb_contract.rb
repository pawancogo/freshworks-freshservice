# frozen_string_literal: true

module Central::Sync::Models
  class CmdbContract < Base
    attr_reader :display_id

    FILTER_ATTRIBUTES = {
      between: {
        created_at: 'cmdb_contracts',
        updated_at: 'cmdb_contracts'
      },
      in: {
        display_id: 'cmdb_contracts',
        id: 'cmdb_contracts'
      }
    }.deep_freeze

    def initialize(args)
      super(args)
      @display_id = args[:display_id]
    end

    private

    def association
      :cmdb_contracts
    end
  end
end
