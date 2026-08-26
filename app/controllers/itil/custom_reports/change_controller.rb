class Itil::CustomReports::ChangeController < Itil::CustomReportsController 

  before_action { |c| c.requires_feature MODULE_VS_FEATURE["change"] }

	def current_module
		@current_module = MODULE_NAME_BY_KEY[3]
	end
	
	def get_mandatory_fields
		[ {:name => "display_id", :label => I18n.t('custom_reports.changes.change_id'),    :field_type => "rs_display_id"}]
	end
end