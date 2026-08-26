module Itil::CustomReports::Utils::ModuleFieldsFetcher

  def cmdb_ci_type_fields
    @inst_cmdb_ci_type_fields ||= Account.current.ci_type_fields.visible
  end

end