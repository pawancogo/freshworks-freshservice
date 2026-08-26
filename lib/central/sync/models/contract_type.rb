# frozen_string_literal: true

module Central::Sync::Models
  class ContractType < Base
    attr_reader :contract_type_id

    FILTER_ATTRIBUTES = {
      between: {
        created_at: 'cmdb_contract_types',
        updated_at: 'cmdb_contract_types'
      },
      in: {
        contract_type_id: 'cmdb_contract_types',
        id: 'cmdb_contract_types'
      }
    }.deep_freeze

    def initialize(args)
      super(args)
      @contract_type_id = args[:contract_type_id]
    end

    private

    def association
      :cmdb_contract_types
    end
  end
end
