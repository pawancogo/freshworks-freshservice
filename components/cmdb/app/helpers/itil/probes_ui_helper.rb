module Itil::ProbesUiHelper
  include Cmdb::LocationsHelper

  def get_userfield_mapping_options(selected=nil)
  	@field_maps ||= Cmdb::AdUserFieldMapping.select("id,name").order('is_default desc, name')
    # setting translation for default mapping
    @field_maps[0].name = I18n.t('ad_user_field_mapping.default_mapping.name')
  	options_from_collection_for_select(@field_maps, :id, :name, selected)
  end

  def get_managed_by_options(selected=nil)
  	@agents_list ||= current_account.agents_from_cache
  	options_from_collection_for_select(@agents_list, :user_id, :name, selected)
  end

  def get_probe_list
    @items.map do |probe|
      obj = probe.attributes
      obj[:sccm_enabled] = probe.sccm?
      obj[:version_check] = check_probe_version(probe)
      obj[:user_list] = probe.reports_users
      obj
    end
  end

  def check_probe_version(probe)
    Gem::Version.new(probe.version) >= Cmdb::Discovery::Constants::PROBE_REPORT_VERSION
  end
end