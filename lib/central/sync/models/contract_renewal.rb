# frozen_string_literal: true

module Central::Sync::Models
  class ContractRenewal < Base
    attr_reader :contract_id

    FILTER_ATTRIBUTES = {
      between: {
        created_at: 'cmdb_contract_renewals',
        updated_at: 'cmdb_contract_renewals'
      },
      in: {
        contract_id: 'cmdb_contract_renewals',
        id: 'cmdb_contract_renewals'
      }
    }.deep_freeze

    def initialize(args)
      super(args)
      @contract_id = args[:contract_id]
    end

    private

    def association
      :renewals
    end
  end
end
