# frozen_string_literal: true

module StatusPage
  module ModuleMappingsHelper
    def create_module_mapping(source:, status_page_id:, disruption_id:, account_id: nil)
      StatusPage::ModuleMapping.create!(
        module: source,
        status_page_id: status_page_id,
        disruption_id: disruption_id,
        account_id: account_id || @account.id
      )
    end
  end
end
