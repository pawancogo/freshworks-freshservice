# frozen_string_literal: true

class Cmdb::ProductsImport
  DEFAULT_FIELDS = { 	name: "0", ci_type: "1", manufacturer: "2", status: "3", mode_of_procurement: "4",
                      depreciation_type: "5", description: "6"}.deep_freeze
  LABEL_VS_COLUMN_NAMES = { "name" => :name, "ci_type" => :ci_type, "manufacturer" => :manufacturer, "status" => :status,
                            "mode_of_procurement" => :mode_of_procurement, "depreciation_type" => :depreciation_type, "description" => :description}.deep_freeze

  def initialize(account, args, user)
    @account = account
    @data_hash = args[:products]
    @format = args[:format]
    @import_user = user
    return unless @format.nil?

    @manage_user = @import_user.privilege?(:manage_agents)
    @manage_contact = @import_user.privilege?(:manage_contacts)
  end
end
