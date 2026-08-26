module Cmdb::ContractTypeFieldsHelper
	def construct_type_default_fields(type)
		return unless Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software] == type.contract_type_id
		content_tag(:div, content_tag(:label, I18n.t('cmdb.contract.license_type')) + select("default_fields", "default_license_type", "<option>Open Source</option>".html_safe , { placeholder: '-- Choose --'}), class: "cntr_name clearfix mt20" ) + content_tag(:div, content_tag(:label, I18n.t('cmdb.contract.license_key')) + text_field("default_fields", "default_license_key", {readonly: true}), class: "cntr_name clearfix mt20")
	end
end
