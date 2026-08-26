module Cmdb::ContractsHelper

	include Contract::ContractConstants
	include ContactsCompaniesHelper
	include Contract::ContractHelperMethods
	include Itil::VendorsHelper

	SELECTORS = [
    	[:active,       'active_contracts' ],
    	[:expired,      'expired_contracts' ],
    	[:all,          'all_contracts' ]
  	]

  	SELECTOR_NAMES = Hash[SELECTORS]
  	CONTRACTS_TAB_WHITELIST = ["#list_activities","#list_assets","#overview","#list_history"]
  	
  	def selector_names
  		SELECTORS.map {|i| [i[0], I18n.t("cmdb.contracts.#{i[1]}")] }
  	end

  	def translate_selector_name(selector)
  		I18n.t("cmdb.contracts.#{SELECTOR_NAMES[selector]}")
  	end

	def construct_dynamic_fields(item, type, vendor_list=[])
		return unless TYPE_KEYS_BY_TOKEN[:software] == type
		content_tag(:div, construct_license_fields(item.try(:current_data)))
	end

	def construct_software_input_field(item, field_name, css_cls, hide_link)
		add_new_link_css = 'pull-right ficon-plus-0 lightgrey itil-add-link'
		add_new_link_css << ' hide' if hide_link
		sw_name = item.new_record? ? nil : item.software_name || '--'
		sw_id = item.try('d42_application_id')
		label = label_tag 'cmdb_contract_d42_application_id', required_star(t('cmdb.contract.' + field_name.downcase))
		label_input = label << hidden_field('cmdb_contract', 'd42_application_id', { value: sw_id, text: sw_name, class: 'required w100 #{css_cls}'})
		element = content_tag(:div, label_input, class: 'span5')
		element
	end

	def construct_input_field(item, field_id, field_name, css_cls, hide_link)
		add_new_link_css = "pull-right ficon-plus-0 lightgrey itil-add-link"
		add_new_link_css << " hide" if hide_link
		field_object = item ? item.send(:cmdb_application) : nil
		label = label_tag "cmdb_contract_#{field_id}",required_star(t('cmdb.contract.'+field_name.downcase))
		label_input = label << hidden_field("cmdb_contract",field_id, {:value => field_object.try(:id), :text => field_object.try(:name),:class => "required w100 #{css_cls}"} )
		element = content_tag(:div, label_input, class: "span5")
		element
	end

	def software_link(contract)
		if Account.current.itam_powered_from_device42?
			"/itam/core/software/#{contract.d42_application_id}"
		else
			"/a/applications/#{contract.application_id}"
		end
	end

	def vendor_link(contract)
		if Account.current.itam_powered_from_device42?
			"/itam/core/vendor/#{contract.d42_vendor_id}"
		else
			"/itil/vendors/#{contract.vendor_id}"
		end
	end

	def fetch_d42_contract_items(contract)
		reader_class = Contract::InventoryService.new(contract)
		return {} if reader_class.items.blank?
		reader_class.call
		items, records_lookup = reader_class.items, reader_class.result[:records_lookup]
		items.index_with do |item|
			records_lookup[Cmdb::ContractItem::D42_ITEM_TYPES.key(item.item_type).to_s.pluralize][item.item_id]
		end
	end

	def get_current_icon renewal
		return "icon-minus-circle" if renewal.pending? || renewal.pending_esign?
		return "icon-cancel-circle" if renewal.rejected? || renewal.expired? || renewal.decline_esign?
		return "grey" if renewal.cancelled?
		return "icon-checkmark-circle"
	end

	def get_history_icon renewal
		return "grey" if disable_history?(renewal)
		return "icon-minus-circle" if renewal.pending? || renewal.pending_esign?
		return "icon-cancel-circle" if renewal.rejected? || renewal.decline_esign?
		return "icon-checkmark-circle"
	end

	def get_history_date renewal
		return formated_date(renewal.approval_processed_at,{:format => :short_day_separated, :include_year => true}) if renewal.approval_processed_at && renewal.renewal_type
		return formated_date(renewal.created_at,{:format => :short_day_separated, :include_year => true})
	end

	def get_status_name renewal
		return I18n.t("cmdb.contract.created") if renewal.renewal_type.nil?
		return I18n.t("cmdb.contract.renewed") if is_renewal?(renewal) && renewal.renewal?
		return I18n.t("cmdb.contract.extended") if is_renewal?(renewal) && renewal.extension?
		case renewal.status
			when STATUS_KEYS_BY_TOKEN[:rejected],STATUS_KEYS_BY_TOKEN[:decline_esign], STATUS_KEYS_BY_TOKEN[:pending_esign], STATUS_KEYS_BY_TOKEN[:esigned]
				return renewal.renewal_status_name
			when STATUS_KEYS_BY_TOKEN[:pending]
				renewal_type = RENEWAL_TYPE_TOKEN_OPTIONS.key(renewal.renewal_type).to_s
				return I18n.t("cmdb.contract.#{renewal_type}_pending")
			when STATUS_KEYS_BY_TOKEN[:draft]
				return I18n.t("cmdb.contract.draft")
		end
		return I18n.t("cmdb.contract.unknown")
	end

	def get_software_products
		sw_type = current_account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:software])
		products = current_account.itil_products.where("category_id = ?",sw_type.id).select("id,name").to_a
		products
	end

	def get_license_type_dropdown_options(license_type)
		if license_type
			[[I18n.t(LICENSE_TYPE_OPTIONS[license_type]),license_type]]
		else
			options = LICENSE_TYPE_OPTIONS.except(LICENSE_TYPE_TOKEN_OPTIONS[:commercial])		
			options.map { |id,license_name| [ I18n.t(license_name) , id ] }
		end
	end

	def get_license_type_attributes(license_type)
		if license_type
			{:class => "select2 required w100" ,:disabled => true} 
		else
			{:class => "select2 required w100" ,:placeholder => '-- Choose --'}
		end
	end

	def construct_license_fields(item)
		field_value = @prefill_cntr_type ? nil : (item ? item.send("license_type") : nil)
		objects_list =  get_license_type_dropdown_options(field_value)
		license_type_attrs = get_license_type_attributes(field_value)
		
		label = label_tag "cmdb_contract_license_type",t('cmdb.contract.license_type')
		label_input = label << select("cmdb_contract","license_type", objects_list, {:selected => field_value}, license_type_attrs) 
		element = content_tag(:div, label_input, class: "span5")

		field_value = item ? item.license_key : nil
		label = label_tag "cmdb_contract_current_data_attributes_license_key", t('cmdb.contract.license_key'), { class: "control-label" }
		label_input = label << text_field("cmdb_contract[current_data_attributes]", "license_key", { value: field_value })
		element += content_tag(:div, label_input, class: "span5 license_key")

		content_tag(:div, element, class: "row-fluid")
	end

	def construct_license_count_field(item)
		field_value = item ? item.license_count : nil 
		label = label_tag nil,required_star(t('cmdb.contract.license_count')), {:class => "control-label", :id => "license_count_label"} 
	
		radio_unlimited = radio_button_tag("cmdb_contract_license_count_radio","unlimited",field_value ? false : true,{:class => "license_radio"}) << t('cmdb.contract.unlimited')
		unlimited_section = label_tag(nil,radio_unlimited,{:class => 'radio unlimited_label'})
		radio_limited = radio_button_tag("cmdb_contract_license_count_radio","limited",field_value ? true : false,{:class => "license_radio"}) << t('cmdb.contract.limited')
		label_limited = label_tag(nil,radio_limited,{:class => 'radio limited_label license_count_limited'})
		limited_section = label_limited << text_field("cmdb_contract[current_data_attributes]","license_count", {:value => field_value, :class => "software_license_count_unlimited"})

		label_input = label << unlimited_section << limited_section 
		content_tag(:div, label_input, class: "span5 software_license_count")
	end

	def construct_field(item, field_id, objects, field_name, css_cls, hide_link)
		return construct_vendor_component(item, field_id, objects, field_name, css_cls, hide_link) if field_id == "vendor_id" && Account.current.itam_vendor_component?
		return construct_vendor_field(item, css_cls) if Account.current.itam_powered_from_device42? && field_id == "vendor_id"
		add_new_link_css = "pull-right ficon-plus-0 lightgrey itil-add-link"
		add_new_link_css << " hide" if hide_link
		objects_list = "<option></option>".html_safe
		field_value = item ? item.send(field_id) : nil 
		objects_list << options_for_select(objects.collect { |p| [p.name,p.id] }, field_value)
		label = label_tag "cmdb_contract_#{field_id}",required_star(t('cmdb.contract.'+field_name.downcase))
		if current_user.privilege?(:manage_configuration_settings) && field_id != "application_id" # Software creation not allowed, so not creating the "Add New" link.
			label = label << link_to(t('cmdb.items.new.add_new_link'), "#",{:id=> "new_#{field_name.downcase}", 
				:title => "New #{field_name}", :class => add_new_link_css,"style" => "padding-bottom: 0 !important;",
				"data-target" => "#add_#{field_name.downcase}","data-submit-label" => t('create'),:rel => "freshdialog", "data-classes" => field_name.eql?("Vendor") ? "side-modal" : ""})
		end
		label_input = label << select("cmdb_contract",field_id, objects_list, {:selected => field_value}, {:class => "select2 required w100 #{css_cls}", :placeholder => t('catalog.category.item.choose') }) 
		element = content_tag(:div, label_input, class: "span5")
		element
	end

	def construct_vendor_field(item, css_cls)
		render(partial: "cmdb/contracts/vendor_dropdown", locals: {
        field_name: 'vendor',
        field_id: 'd42_vendor_id',
        class_names: "select2 required w100 #{css_cls}",
        selected_vendor_id: item.vendor.try(:id),
				selected_vendor_name: item.vendor.try(:name),
        placeholder_value: I18n.t('lookup_fields.placeholders.input_placeholder'),
        no_match_text:  I18n.t('lookup_fields.placeholders.no_data_found'),
      })
  end

  def construct_vendor_component(item, field_id, objects, field_name, css_cls, hide_link)
  	add_new_link_css = "pull-right ficon-plus-0 lightgrey itil-add-link"
		add_new_link_css << " hide" if hide_link
  	label = label_tag "cmdb_contract_#{field_id}", required_star(t('cmdb.contract.' + field_name.downcase))
  	if current_user.privilege?(:manage_configuration_settings) && field_id != "application_id"
			label = label << link_to(t('cmdb.items.new.add_new_link'), "#", {:id => "new_#{field_name.downcase}",
				:title => "New #{field_name}", :class => add_new_link_css, "style" => "padding-bottom: 0 !important;",
				"data-target" => "#add_#{field_name.downcase}", "data-submit-label" => t('create'), :rel => "freshdialog", "data-classes" => field_name.eql?("Vendor") ? "side-modal" : ""})
  	end
		label_input = label << vendor_component(item, field_id, objects, field_name, css_cls, hide_link)
		element = content_tag(:div, label_input, class: "span5")
		element
  end

  def vendor_component(item, field_id, objects, field_name, css_cls, hide_link)
  	field_value = item ? item.send(field_id) : nil
  	render(partial: "itil/vendors_dropdown", locals: {
        field_name: "cmdb_contract[vendor_id]",
        field_id: "vendor_id",
        class_names: "select2 required w100  #{css_cls}",
        selected_vendor_id: field_value,
        placeholder_value: I18n.t('lookup_fields.placeholders.input_placeholder'),
        automate_id: '',
        no_match_text:  I18n.t('lookup_fields.placeholders.no_data_found'),
    })
  end

	def filter_list
		selector_names.map do |s|
			cls = (current_filter.to_sym == s[0]) ? "active" : ""
			link_to(s[1].clone, "/cmdb/contracts/filter/#{s[0].to_s}" , { 	:"data-pjax" => "#body-container", :class => cls } ) 
		end
  	end

  	def current_filter
    	cookies[:contract_filter] = (params[:filter_name] ? params[:filter_name] : (!cookies[:contract_filter].blank?) ? cookies[:contract_filter] : "all" )
  	end

  	def current_selector_name
  		translate_selector_name(current_filter.to_sym)
  	end

  	def render_as_list field, form_field_prefix="cmdb_contract[current_data_attributes]"
  		field_value = (@contract && !@prefill_cntr_type) ? ( @contract.current_data.send(field.name) || '' ) : ''
		CustomFields::View::DomElement.new(nil, form_field_prefix, :contract_type, field, field.label, field.dom_type, 
			field.required, true, field_value, field.dom_placeholder, field.bottom_note).construct
	end 

	def show_field field, field_value, new_record
		head = content_tag(:span, CGI.unescapeHTML(field.label), class: 'field-label ellipsis tooltip', title: CGI.unescapeHTML(field.label), 'data-ellipsis': true)
		field_value = field_value ? I18n.t('plain_yes') : I18n.t('plain_no') if (field.dom_type == :checkbox && !new_record)
		return [head, "-"] if field_value.blank?

		field_value = CGI.unescapeHTML(field_value) if field.field_type == :custom_dropdown
		field_value = formated_date field_value, {:format => :short_day_separated,:include_year => true} if field.dom_type == :date
		field_value = h(field_value).gsub(/\n/, '<br />').html_safe if field.dom_type == :paragraph
		case field.dom_type
			when :url
				href_val = is_valid_url?(field_value) ? field_value : "javascript:void(0);"
				value = content_tag(:a, field_value, href: href_val, target: '_blank', rel: 'noreferrer', class: 'field-value ellipsis tooltip', 'title': field_value, 'data-ellipsis': true)
			when :phone_number
				value = content_tag(:span, field_value, class: 'field-value can-make-calls ellipsis tooltip', 'data-phone-number': field_value, title: field_value, 'data-ellipsis': true)
			when :paragraph
				value = content_tag(:span, field_value, :class => 'field-value break-word paragraph')
			else
				value = content_tag(:span, field_value, class: 'field-value ellipsis tooltip', title: field_value, 'data-ellipsis': true)
		end
		return [head, value]
	end

	def get_docusign_attachment_names attachment_ids
		@contract.attachments.select("content_file_name").where(["id in (?)",attachment_ids]).collect(&:content_file_name).join(",")
	end

	def get_validity
		start_date,end_date = @contract.start_date,@contract.end_date
		if !end_date
			"Perpetual"
		else
			"#{formated_date(start_date,{:format => :short_day_separated, :include_year => true}) } to #{formated_date(end_date,{:format => :short_day_separated, :include_year => true})}"
		end
	end

	def contract_nomenclature(key,item)
		item.is_a?(Cmdb::Contract) && item.software_contract? ? key+'_software' : ci_type_to_asset_type(key)
	end

  def construct_clear_option(field_value, form_type = 'default')
    content_tag(:span, I18n.t('clear'), class: 'clear_date_time ' + (( field_value != '' && form_type != 'extension') ? 'active' : ''))
  end

	def contract_vendor_name(contract)
		return contract.vendor_name unless Account.current.itam_powered_from_device42?

		@vendors_by_id&.dig(contract.d42_vendor_id)&.name || contract.vendor_name
	end

	private 

	#future renewal object and current contract cancelled
	def disable_history? renewal
		renewal.future? && (@current_contract_data.cancelled? || renewal.cancelled?)
	end

	def is_renewal? renewal
		[STATUS_KEYS_BY_TOKEN[:expired],STATUS_KEYS_BY_TOKEN[:approved],
		 STATUS_KEYS_BY_TOKEN[:active], STATUS_KEYS_BY_TOKEN[:cancelled]].include?(renewal.status) 
	end

	def show_empty_state?
		return can_show_empty_state? && current_user.privilege?(:manage_contracts) && !current_account.cmdb_contracts.exists?
	end

	def empty_state_config
		return EMPTY_STATE_CONFIG
	end
end
