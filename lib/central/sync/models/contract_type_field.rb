# frozen_string_literal: true

module Central::Sync::Models
  class ContractTypeField < Base
    attr_reader :contract_type_id

    FILTER_ATTRIBUTES = {
      between: {
        created_at: 'cmdb_contract_type_fields',
        updated_at: 'cmdb_contract_type_fields'
      },
      in: {
        contract_type_id: 'cmdb_contract_type_fields',
        id: 'cmdb_contract_type_fields'
      }
    }.deep_freeze

    def initialize(args)
      super(args)
      @contract_type_id = args[:contract_type_id]
    end

    private

    def association
      :contract_type_fields
    end
  end
end
