class Cmdb::Contract
  module License
    extend ActiveSupport::Concern

    included do
      validates_presence_of :application_id, if: Proc.new { software_contract? && !::Account.current.itam_powered_from_device42? }
      validates_presence_of :d42_application_id, if: Proc.new { software_contract? && ::Account.current.itam_powered_from_device42? }
      validates_numericality_of :license_count, allow_nil: true, only_integer: true, greater_than_or_equal_to: 0, message: ::I18n.t('cmdb.contract.invalid_license_count')
      validates_inclusion_of :license_type, :in => ::Contract::ContractConstants::LICENSE_TYPE_OPTIONS.keys, :if => :software_contract?

      ::Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS.each_key do |item|
        scope "#{item}_licenses".to_sym, -> {joins(:current_data).
          where(["license_type = ?",::Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[item.to_sym]])}
      end

      ::Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS.each_key do |license_type|
        define_method "#{license_type}_license?" do
          software_contract? && self.license_type == ::Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[license_type]
        end
      end
    end

    def license_type_name
      ::Contract::ContractConstants.license_type_names[self.license_type]
    end
  end
end
