# encoding: utf-8
module SupportHelper
	include Portal::PortalFilters
  include Redis::RedisKeys
  include Redis::PortalRedis
  include Portal::Helpers::Article
  include ConversationHelperMethods
  include Support::V2::CloudAttachmentHelper
  include Support::V2::UserHelper
  include Support::V2::PortalCustomizationHelper
  include Support::V2::HomeHelper
  # TODO-RAILS3 the below helpers are added to use liquids truncate
  # HACK Need to scope down liquid helpers and include only the required ones
  # and ignore all rails helpers in portal_view
  include Liquid::StandardFilters
  include Admin::BusinessRulesHelper
  include Support::FontsHelper
  include Itil::ConstructLookupField
  include Support::V2::PageMetaGenerator
  include ActionView::Helpers::AssetTagHelper

	def time_ago(date_time)
		%( <span class='timeago' title='#{short_day_with_time(date_time)}' data-timeago='#{date_time}' data-livestamp='#{date_time}'>
			#{distance_of_time_in_words_to_now date_time} #{I18n.t('date.ago')}
		   </span> ).html_safe unless date_time.nil?
	end

	def short_day_with_time(date_time)
		formated_date(date_time,{:include_year => true})
	end

  def default_responsive_settings portal
    if( portal['settings']['nonResponsive'] != "true" )
      user_scalable = Account.current.support_v2_enabled? ? '' : 'user-scalable=no, '

      %(<link rel="apple-touch-icon" href="#{AssetHelper.cdn_url("logos/touch/touch-icon-iphone.png")}" />
    	  <link rel="apple-touch-icon" sizes="72x72" href="#{AssetHelper.cdn_url("logos/touch/touch-icon-ipad.png")}" />
        <link rel="apple-touch-icon" sizes="114x114" href="#{AssetHelper.cdn_url("logos/touch/touch-icon-iphone-retina.png")}" />
    	  <link rel="apple-touch-icon" sizes="144x144" href="#{AssetHelper.cdn_url("logos/touch/touch-icon-ipad-retina.png")}" />
    	  <meta name="viewport" content="width=device-width, #{user_scalable}initial-scale=1.0" /> )
    end
  end

	def formated_date(date_time, options={})
	    default_options = {
	      :format => :short_day_with_time,
	      :include_year => false,
	      :translate => true
	    }
	    options = default_options.merge(options)
	    time_format = Account.current.date_type(options[:format])
	    unless options[:include_year]
	      time_format = time_format.gsub(/,\s.\b[%Yy]\b/, "") if (date_time.year == Time.now.year)
	    end
	    final_date = options[:translate] ? (I18n.l date_time , :format => time_format) : (date_time.strftime(time_format))
	end

  def default_meta meta
    output = []
    output << %(
      <meta charset="utf-8" />
      <meta http-equiv="X-UA-Compatible" content="IE=edge,chrome=1" />

      <meta name="description" content="#{ meta['description'] }" />
      <meta name="author" content="#{ meta['author'] }" /> )

    output << %( <meta name="keywords" content="#{ meta['keywords'] }" /> ) if meta['keywords'].present?
    output << %( <link rel="canonical" href="#{ meta['canonical'] }" /> ) if meta['canonical'].present?

    output.join('')
  end

	# Top page login, signup and user welcome information
	def welcome_navigation portal
		output = []

		# Showing welcome text before login link
		output << %(<div class="welcome">#{ t('header.welcome') })

		# Showing logged in user name or displaying as Guest
		output << %(<b>#{ h((portal['user']).to_s) || t('header.guest') }</b> </div> )

		# Showing portal login link or signout link based on user logged in condition
		if portal['user']
			# Showing profile settings path for loggedin user
			output << %(<b><a href="#{ portal['profile_url'] }">#{ t('header.edit_profile') }</a></b>)
			# Showing Signout path for loggedin user
			output << %(- <b><a href="#{ portal['logout_url'] }">#{ t('header.signout') }</a></b>)
		else
			# Showing login path for non-loggedin user
			output << %(<b><a href="#{ portal['login_url'] }">#{ t('header.login') }</a></b>)
			# Showing signup url based on customer portal settings feature
			output << %(&nbsp;<b><a href="#{ portal['signup_url'] }">#{ t('signup') }</a></b>) if portal['can_signup_feature']
		end

		output.join(" ").html_safe
	end

	# rubocop:disable Layout/AlignParameters
	# rubocop:disable Style/HashSyntax
	# Helpcenter search, ticket creation buttons
	def helpcenter_navigation portal
		output = []
		output << %( <nav> )
		if portal['can_submit_ticket_without_login']
			output << %( <div>
							<a href="#{ portal['new_ticket_url'] }" class="mobile-icon-nav-newticket new-ticket ellipsis">
								<span> #{ I18n.t('header.new_support_ticket') } </span>
							</a>
						</div>)
		else
			if portal['can_signup_feature']
				output << content_tag(:div,
															I18n.t('portal.login_signup_to_submit_ticket',
																			:login_url => portal['login_url'],
																			:signup_url => portal['signup_url']).html_safe,
															:class => "hide-in-mobile")
			else
				output << content_tag(:div,
															I18n.t('portal.login_to_submit_ticket',
																			:login_url => portal['login_url']).html_safe,
															:class => "hide-in-mobile")
			end
		end
		output << %(	<div>
							<a href="#{ portal['tickets_home_url'] }" class="mobile-icon-nav-status check-status ellipsis">
								<span>#{ I18n.t('header.check_ticket_status') }</span>
							</a>
						</div> )
		output << %( <div> <a href="#" class="mobile-icon-nav-contact contact-info ellipsis">
						<span>#{ h(portal['contact_info']) }</span>
					 </a> </div> ) if portal['contact_info']

		output << %(</nav>)
		output.join(" ").html_safe
	end
	# rubocop:enable Layout/AlignParameters
	# rubocop:enable Style/HashSyntax

	# Portal tab navigation
	def portal_navigation portal
		output = []
		output << %( <nav class="page-tabs"> )
		if(portal['tabs'].present?)
			output << %(<div class="nav-link" id="header-tabs">)
			portal['tabs'].each do |tab|
				active_class = (tab['tab_type'] == portal['current_tab']) ? "active" : ""
				output << %( <a href="#{tab['url']}" class="#{active_class}">#{tab['label']}</a>) if(tab['url'])
			end
			output << %(</div>)
		end
		output << %(</nav>)
		output.join("").html_safe
	end

	# User image page
	def profile_image user, more_classes = "", width = "50px", height = "50px", profile_size = 'thumb'
		output = []
		output << %( 	<div class="user-pic-thumb image-lazy-load #{more_classes}"> )
		if user['profile_url']
			output << %( <img src="#{asset_host_url}/images/misc/profile_blank_thumb.gif" onerror="imgerror(this)" class="#{profile_size}" rel="lazyloadimage"  data-src="#{user['profile_url']}" /> )
		else
			username = user['name'].lstrip

			if isalpha(username[0])
				output << %(<div class="#{profile_size} avatar-text circle text-center profile-bg-#{unique_code(username)}">)
				output << %( #{username[0]} )
				output << %( </div>)
			else
				output << %( <img src="#{asset_host_url}/images/misc/profile_blank_thumb.gif" onerror="imgerror(this)" class="#{profile_size}" />)
			end
		end
		output << %( </div> )
		output.join("").html_safe
	end

	def filler_for_solutions portal
		%( <div class="no-results">#{ I18n.t('portal.no_articles_info_1') }</div>
		   <div class="no-results">#{ I18n.t('portal.no_articles_info_2') }</div> )
	end

	def filler_for_folders folder
		%( <div class="no-results">#{ I18n.t('portal.folder.filler_text', :folder_name => h(folder['name'])) }</div> )
	end

	# Logo for the portal
	def logo portal
		_output = []
		_output << %(<a href='#{portal['linkback_url']}' class='portal-logo'>)
		# Showing the customer uploaded logo or default logo within an image tag
		_output << %(<span class="portal-img"><i></i>
										<img src='#{portal['logo_url']}' alt="#{I18n.t('logo')}"
										 		onerror="default_image_error(this)" data-type="logo" />
								 </span>)
		_output << %(</a>)
		_output.join.html_safe
	end

	def portal_fav_ico
		"<link rel='shortcut icon' href='#{current_portal.favicon_url_from_cache}' />".html_safe
	end

	# Default search filters for portal
	def default_filters search
		output = []
		output << %(<ul class="nav nav-pills nav-filter">)
			search.filters.each do |f|
				output << %(<li class="#{search.current_filter == f[:name] ? "active" : ""}">)
				output << link_to(t("portal.search.filters.#{f[:name]}"), h(f[:url]))
				output << %(</li>)
			end
		output << %(</ul>)
		output.join
	end

	def link_to_category(category, *args)
		content_tag(:a, "#{category.name}", { :href => category.url, :title => category.name })
	end

	def link_to_folder_with_count folder, *args
		link_opts = link_args_to_options(args)
		label = " #{h(folder['name'])} <span class='item-count'>#{folder['articles_count']}</span>".html_safe
		content_tag :a, label, { :href => folder['url'], :title => folder['name'] }.merge(link_opts)
	end

	# Ticket specific helpers
	def survey_text survey_result
		if survey_result != 0
			Account.current.survey.title(survey_result)
		end
	end

	def status_alert ticket
		_text = []
		_text << %( <b> #{ ticket['status'] } </b> )
		_text << I18n.t('since_time', :time_words => timediff_in_words(Time.now() - ticket['status_changed_on']))
		_text << %( <a href='#reply-to-ticket' data-proxy-for='#add-note-form'
			data-show-dom='#reply-to-ticket'>#{ t('portal.tickets.reopen_reply') }</a> ) if ticket['closed?'] && !ticket['archive_ticket?']
		%(<div class="alert alert-ticket-status">#{_text.join(" ").html_safe}</div>)
	end

	def widget_prefilled_value field
		format_prefilled_value(field, prefilled_value(field)) unless params[:helpdesk_ticket].blank?
	end

	def prefilled_value field
		if field.is_default_field?
			return URI::DEFAULT_PARSER.unescape(params[:helpdesk_ticket][field.name] || "")

		elsif params[:helpdesk_ticket][:custom_field].present?
			return nested_field_prefilled_value(field) if field.field_type == 'nested_field'
			return URI::DEFAULT_PARSER.unescape(params[:helpdesk_ticket][:custom_field][field.name] || "")
		end
	end

	def format_prefilled_value field, value
		return value.to_i if ['priority', 'status', 'group', 'agent'].include?(field.name)
		return (value.to_i == 1 || value.to_s == 'true') if field.dom_type == 'checkbox'
		value
	end

	def nested_field_prefilled_value field
		form_value = {}
		field.nested_levels.each do |ff|
			form_value[(ff[:level] == 2) ? :subcategory_val : :item_val] = URI::DEFAULT_PARSER.unescape(params[:helpdesk_ticket][:custom_field][ff[:name]] || "")
		end
		form_value.merge!({:category_val => URI::DEFAULT_PARSER.unescape(params[:helpdesk_ticket][:custom_field][field.name] || "") })
	end

	def ticket_field_container(form_builder, object_name, field, field_value = '', pl_value_id = nil, in_support_portal: false)
		element_opts = { pl_value_id: pl_value_id, in_support_portal: in_support_portal }
		dom_type = Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type) ?
								 Helpdesk::TicketField::NESTED_FIELD : field.dom_type
		case dom_type
		when 'checkbox' then
			required = (field[:required_in_portal] && field[:editable_in_portal])
			%(  <div class="controls checkbox-group">
					<label class="checkbox #{required ? 'required' : '' }" data-field-label="#{field.field_name}">
						#{ ticket_form_element form_builder, :helpdesk_ticket, field, field_value, {pl_value_id: pl_value_id} } #{  CustomTranslate.label(field[:label_in_portal]) }
					</label>
				</div> ).html_safe
		when Helpdesk::TicketField::NESTED_FIELD then
			%( <div class="nested_controls">
				#{ ticket_label object_name, field }
			#{ ticket_form_element form_builder, :helpdesk_ticket, field, field_value, {pl_value_id: pl_value_id}}
				</div>).html_safe
		when "content" then
			%( #{ ticket_form_element form_builder, :helpdesk_ticket, field, field_value, { pl_value_id: pl_value_id }}).html_safe
		else
			%( #{ ticket_label object_name, field }
	   			<div class="controls #{field.mini_para_field? ? 'mini-para-controls' : ''}">
	   				#{ ticket_form_element form_builder, :helpdesk_ticket, field, field_value, element_opts}
	   			</div> ).html_safe
		end
	end

	def ticket_label(object_name, field)
		required = (field[:required_in_portal] && field[:editable_in_portal])
		element_class = " #{required ? 'required' : '' } control-label #{field[:name]}-label"
		label_tag "#{object_name}_#{field[:name]}", get_label_in_portal(field).html_safe, :class => element_class, 'data-field-label' => field.field_name if field.field_name.present?
	end

	def ticket_form_element form_builder, object_name, field, field_value = "", html_opts = {}
		dom_type = Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type) ?
								 Helpdesk::TicketField::NESTED_FIELD : field.dom_type
		pl_value_id = html_opts.delete(:pl_value_id)
		in_support_portal = html_opts.delete(:in_support_portal) { false }
		required = (field.required_in_portal && field.editable_in_portal)
		element_class = " #{required ? 'required' : '' } #{ dom_type }"
		element_class += ' section_field' if field.section_field?
		element_class += ' dynamic_sections' if field.has_section?
		field_name = field_name.blank? ? field.field_name : field_name
		object_name = "#{object_name.to_s}#{ (!field.is_default_field?) ? '[custom_field]' : '' }"

		case dom_type
		when "content" then
			field.field_options.stringify_keys!
			element_class = CGI.unescapeHTML(field.field_options["content_details"])
		when 'requester' then
			render(partial: '/support/shared/requester', locals: {object_name: object_name, field: field, html_opts: html_opts, value: field_value})
		when 'widget_requester' then
			render(partial: '/support/shared/widget_requester', locals: {object_name: object_name, field: field, html_opts: html_opts, value: field_value})
		when 'text', 'number', 'decimal' then
			text_field(object_name, field_name, {class: element_class + ' span12', value: field_value, "data-field-name": field_name}.merge(html_opts))
		when 'paragraph' then
			paragraph_element(field, field_name, field_value, object_name, html_opts, element_class)
		when 'dropdown' then
			field_choices = (field.field_type == 'default_status') ? field.visible_status_choices : field.html_unescaped_choices(@ticket, 'requester_choices', in_support_portal: in_support_portal)
			selected_hash = {selected: (field.is_default_field? and is_num?(field_value)) ? field_value.to_i : field_value}
			select(object_name, field_name, field_choices, selected_hash, {class: element_class, "data-field-name": field_name})
		when 'dropdown_blank' then
			if field.field_type.eql?("default_department".freeze) && department_search_enabled?
				department = current_account.departments.find_by(id: field_value) unless field_value.blank?
				requested_for_user = @ticket.try(:requested_for_user)
				element =   render(partial: "/itil/departments/department_scripts", locals: { department: (department ), id: "#{object_name}_#{field_name}",
																																											allowclear: (@ticket.new_record? ? true : false), user_id: requested_for_user.try(:id) , for_requester: true })
				element += text_field(object_name, field_name, class: element_class, value: '', "data-field-name": field_name) # rubocop:disable Lint/UselessAssignment
			elsif field.all_lookup_field?
         construct_lookup_field(field, object_name, field_name, element_class, field_value, field.multi_lookup_field?)
			elsif field.multi_select_field?
				selected_value = (field_value || []).select(&:present?).map { |x| x[:id] }
				options = { selected: selected_value }
				html_opts = { class: element_class, multiple: true, 'data-field-name': field_name }
				select(object_name, field_name, field.html_unescaped_choices(@ticket, 'requester_choices'), options, html_opts)
			else
				options = {include_blank: '...', selected: (field.is_default_field? and is_num?(field_value)) ? field_value.to_i : field_value}
				# Disable the deactivated agent choice value if it's deactivated agent
				options[:disabled] = options[:selected] if field.field_type.eql?('default_agent') && field_name.eql?('responder_id') && @ticket.responder&.deactivated_agent?
				select(object_name, field_name, field.html_unescaped_choices(@ticket, 'requester_choices'), options, {class: element_class, "data-field-name": field_name})
			end
		when 'nested_field' then
			# only xss injected in nested field is executed in UI
			if field_value.is_a?(String)
				field_value = RailsFullSanitizer.sanitize(field_value)
			elsif field_value.is_a?(Hash)
				field_value.each { |k, v| field_value[k] = RailsFullSanitizer.sanitize(v) }
			end
			nested_options = {include_blank: '...', selected: field_value, pl_value_id: pl_value_id}
			nested_html_options = {class: element_class, "data-field-name": field_name}
			nested_field_tag(object_name, field_name, field, nested_options, nested_html_options, field_value, true, required)
		when 'hidden' then
			hidden_field(object_name, field_name, value: field_value)
		when 'checkbox' then
			check_box_html = {class: element_class, "data-field-name": field_name}
			if pl_value_id
				id = gsub_id object_name + '_' + field_name + '_' + pl_value_id
				check_box_html.merge!({id: id})
			end
			(required ? check_box_tag(%{#{object_name}[#{field_name}]}, 1, !field_value.blank?, check_box_html) :
				 check_box(object_name, field_name, check_box_html.merge!({checked: field_value.to_s.to_bool})))
		when "html_paragraph" then
			_output = []
			form_builder.fields_for(:ticket_body, @ticket.ticket_body) do |ff|
				element_class = " #{required ? 'required_redactor' : '' } #{ dom_type }"
				text_area_opts = { class: element_class + " span12", value: field_value, rows: 6, "data-field-name": "description_html" }.merge(html_opts)
				_output << %( #{ ff.text_area(field_name, text_area_opts) } )
			end
			_output << %( #{ render(partial: "/support/shared/attachment_form") } ) if(params['action'] != 'apply_workspace')
			_output.join
		when 'dropdown_blank' then
			options = {selected: field_value}
			options.update({include_blank: '...'}) unless field.field_type.eql?('default_department')
			select(object_name, field_name, field.html_unescaped_choices(@ticket, 'requester_choices'), options, {class: element_class, "data-field-name": field_name})
		when 'date' then
			element_class = "#{required ? 'required' : ''}"
			time_field = field.date_only? ? '' : text_field(object_name, "#{field_name}_time", class: "datepair time_input #{element_class}", placeholder: 'HH:MM', value: account_date_format(field_value, 'time'), maxlength: 10, 'data-field-name': "#{field_name}_time")
			content_tag(:div, content_tag(:span, I18n.t('clear'), class: 'clear_date_time ' + ((account_date_format(field_value, 'date') != '' || account_date_format(field_value, 'time') != '') ? 'active' : '')) +
				text_field(object_name, "#{field_name}_date", :class => "datepair date #{element_class}", :placeholder => placeholder_format,
									 :value => account_date_format(field_value, 'date'), 'data-dateformat' => current_account.dateformat_type(:form_datepicker), :"data-field-name" => "#{field_name}_date") + time_field, class: 'date_time_box')
		end
	end

	# The field_value(init value) for the nested field should be in the the following format
	# { :category_val => "", :subcategory_val => "", :item_val => "" }
 # rubocop:disable Cop/CopDisableFinder, Layout/IndentationConsistency
	def nested_field_tag(_name, _fieldname, _field, _opt = {}, _htmlopts = {}, _field_values = {}, in_portal = false, required)
		_javascript_opts = {
		  :data_tree => _field.translated_nested_choices,
		  :initValues => _field_values,
		  :disable_children => false
		}.merge!(_opt)
		_javascript_opts[:apply_workspace] = params[:action] == 'apply_workspace'
		if _opt[:pl_value_id].present?
			_htmlopts.merge!({:id => gsub_id("#{_name}_#{_fieldname}_#{_opt[:pl_value_id]}")})
			_category = select(_name, _fieldname, _field.html_unescaped_choices, _opt, _htmlopts)

			_field.translated_nested_levels.each do |l|
				# label_in_portal is present only in the ticket field.
				_label_value = (l[(_field.is_a?(Helpdesk::TicketField) && in_portal) ? :label_in_portal : :label]).html_safe
        _htmlopts.merge!({:id => gsub_id("#{_name}_#{l[:name]}_#{_opt[:pl_value_id]}")})
				field_helper_name = "#{_fieldname}_level_#{l[:level]}"
				_htmlopts[:"data-field-name"] = field_helper_name
        _javascript_opts[(l[:level] == 2) ? :subcategory_id : :item_id] = gsub_id(_name +"_"+ l[:name]+"_"+_opt[:pl_value_id])
        _category += content_tag :div, +(label_tag (_label_value), nested_field_span(_label_value, required), 'data-field-label' => field_helper_name) + select(_name, l[:name], [], _opt, _htmlopts), class: "level_#{l[:level]}", 'data-field-section':  field_helper_name
      end

      (_category + javascript_tag("jQuery('##{gsub_id(_name +"_"+ _fieldname+"_"+_opt[:pl_value_id])}').nested_select_tag(#{_javascript_opts.to_json});"))
		else
			_category = select(_name, _fieldname, _field.html_unescaped_choices, _opt, _htmlopts)
            _is_change_field_in_portal = (_field.is_a?(Itil::ChangeField) && in_portal)
			_field.translated_nested_levels.each do |l|
				# label_in_portal is present only in the ticket field.
				_label_value = (l[(_field.is_a?(Helpdesk::TicketField) && in_portal) ? :label_in_portal : :label]).html_safe
            _label_for = _is_change_field_in_portal ? "#{_name}_#{l[:name]}" : _label_value
			  _htmlopts[:"data-domhelper-name"] = l[:name]
				field_helper_name = "#{_fieldname}_level_#{l[:level]}"
				_htmlopts[:"data-field-name"] = field_helper_name
			  _javascript_opts[(l[:level] == 2) ? :subcategory_id : :item_id] = gsub_id(_name +"_"+ l[:name])
            _category += content_tag :div, + (label_tag (_label_for), nested_field_span(_label_value, required), 'data-field-label' => field_helper_name) + select(_name, l[:name], [], _opt, _htmlopts), class: "level_#{l[:level]}", 'data-field-section':  field_helper_name
			end
			_category + javascript_tag("jQuery('##{gsub_id(_name +"_"+ _fieldname)}').nested_select_tag(#{_javascript_opts.to_json});")
		end
	end
 # rubocop:enable Cop/CopDisableFinder, Layout/IndentationConsistency
	# NON-FILTER HELPERS

	# rubocop:disable Cop/CopDisableFinder, Layout/IndentationStyle
	# Search url for different tabs
	def tab_based_search_url
	  current_filter = defined?(@search) ? @search.current_filter.to_s : @current_tab
	  case current_filter
	  when 'tickets'
	    support_search_tickets_path
	  when 'solutions'
	    support_search_solutions_path
	  when 'changes'
	    changes_support_search_path
	  else
	    support_search_path
	  end
	end
	# rubocop:enable Cop/CopDisableFinder, Layout/IndentationStyle

	def field_display_value(field, item)
		is_change = item.class.name == 'Itil::Change'.freeze
		_field_type = field.field_type
		_field_value = is_change ? item.field_value(field.field_name) : field.is_default_field? ? item.send(field.field_name) : item.custom_field_value(field.name)
		_dom_type = (_field_type == "default_source") ? "dropdown" : field.dom_type

		case _dom_type
			when "dropdown", "dropdown_blank"
			    if(_field_type == "default_agent")
					item.responder.name if item.responder
			    elsif(_field_type == "nested_field" || _field_type == "nested_child" || _field_type == "category_child")
			    	is_change ? (item.send(field.name)) : ((_field_type == "category_child") ? item.send(field.name) : item.custom_field_value(field.name))
			    elsif field.multi_select_field?
			    	_field_value.map { |i| i[:text] }.join(", ")
			    elsif field.lookup_field?
			    	_field_value&.dig(:value)
			    elsif field.multi_lookup_field?
			    	_field_value.map { |i| i[:value] }.join(", ")
			    else
					if is_change
						field.dropdown_selected(field.html_unescaped_choices(item), _field_value)
					else
						field.dropdown_selected(((_field_type == "default_status") ?
							field.all_status_choices : field.html_unescaped_choices(item)), _field_value)
					end
			    end
			when "date"
        		return "" unless _field_value
        		options = {include_year: true}
         		options[:format] = :short_day_with_week if !is_change && field.date_only?
        		formated_date(_field_value, options)
			when "checkbox"
				_field_value ? I18n.t('plain_yes') : I18n.t('plain_no')
			else
			  	is_change ? _field_value.to_s : _field_value
		end
	end

	# To-Do: Need to modularize below change_field_display_value method with ticket_field_display_value
	def change_field_display_value(field, change)
		_field_type = field.field_type
		_field_value = change.field_value(field.field_name)
		_dom_type = (_field_type == "default_source") ? "dropdown" : field.dom_type

		case _dom_type
			when "dropdown", "dropdown_blank"
			    if(_field_type == "default_agent")
					change.responder.name if change.responder
			    elsif(_field_type == "nested_field" || _field_type == "nested_child" || _field_type == "category_child")
			    	change.send(field.name)
			    elsif field.multi_select_field?
			    	_field_value.map { |i| i[:text] }.join(", ")
			    elsif field.lookup_field?
			    	_field_value&.dig(:value)
			    elsif field.multi_lookup_field?
			    	_field_value.map { |i| i[:value] }.join(", ")
			    else
					field.dropdown_selected(field.html_unescaped_choices(change), _field_value)
			    end
			when "date"
        		return "" unless _field_value
        		formated_date(_field_value, {:include_year => true})
			when "checkbox"
				_field_value ? I18n.t('plain_yes') : I18n.t('plain_no')
			else
			  	_field_value.to_s
		end
	end

	# rubocop:disable Style/HashSyntax
	def ticket_field_form_value(field, ticket)
		form_value = (field.is_default_field?) ?
										 ticket.send(field.field_name) : ticket.custom_field_value(field.name)

		if(Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type))
			form_value = {}
			field.nested_levels.each do |ff|
			form_value[(ff[:level] == 2) ? :subcategory_val : :item_val] = (field.field_type == Helpdesk::TicketField::DEFAULT_CATEGORY) ?
						ticket.send(ff[:name]) : ticket.custom_field_value(ff[:name])
			end
			form_value.merge!({:category_val => (field.field_type == Helpdesk::TicketField::DEFAULT_CATEGORY) ?
						ticket.send(field.name) : ticket.custom_field_value(field.name)})
		end

		return form_value
	end
	# rubocop:enable Style/HashSyntax

	def default_ticket_list_item ticket
		label_class_name = ticket['active?'] ? "label-status-pending" : "label-status-closed"

		unless ticket['requester'] or User.current.eql?(ticket['requester'])
			time_ago_text = I18n.t('ticket.fb_portal_created_on', username: h(ticket['requester']['name']), date: time_ago(ticket['created_on']))
		else
			time_ago_text = I18n.t('ticket.fb_portal_created_on_same_user', date: time_ago(ticket['created_on']))
		end
		unless ticket['freshness'] == "new"
			unique_agent = "#{I18n.t("ticket.assigned_agent")} : <span class='emphasize'> #{ h(ticket['agent']) }</span>"
		end

		%( <div class="c-row c-ticket-row">
			<span class="status-source sources-detailed-#{ ticket['source_name'].downcase }"> </span>
			<span class="#{label_class_name} label label-small">
				#{ ticket['status'] }
			</span>
			<div class="ticket-brief">
				<div class="ellipsis">
					<a href="#{ ticket['portal_url'] }" class="c-link" title="#{ h(ticket.description_text) }">
						#{ h(ticket['subject']) } ##{ ticket['id'] }
					</a>
				</div>
				<div class="help-text">
					#{ time_ago_text }
					#{ unique_agent }
				</div>
			</div>
		</div> ).html_safe
	end

	# Portal placeholders to access dynamic data inside javascripts
	def portal_access_varibles
		output = []
		output << %( <script type="text/javascript"> )
		output << %(  	var portal = #{portal_javascript_object}; )
		output << %( </script> )
		output.join("").html_safe
	end

  def portal_javascript_object
    portal_hash = { language: portal_info['language'], name: h(portal_info.portal_name), contact_info: h(portal_info.contact_info), current_page_name: current_page_name,
      current_tab: @current_tab, preferences: portal_preferences, esm_enabled: true,
      image_placeholders: { spacer: spacer_image_url, profile_thumb: "#{asset_host_url}/assets/misc/profile_blank_thumb.gif", profile_medium: "#{asset_host_url}/assets/misc/profile_blank_medium.gif" }, app_env: Rails.env
    }
    multi_portal_enabled = Account.current.esm_multiple_portals_itsm?
    portal_hash.merge!(page_type: params['page_type'], fd_ticket_id: @auth_params&.dig('fd_ticket_id'), fd_domain: Account.current.freshdesk_account.configs.dig(:inputs, :fd_domain)) if params['page_type'].eql?('freshdesk')
    portal_hash[:workspace_data] = esm_info
    portal_hash[:mode] = Account.current.mode
    portal_hash[:esm_multiple_portals_itsm] = multi_portal_enabled
    portal_hash[:workspace_ids] = multi_portal_enabled ? Portal.current_or_main.portal_scoped_workspace_display_ids : Account.current.all_ws_from_cache_by_display_id.keys
    portal_hash.to_json
  end

  def current_page_name
    current_page_token
  rescue
    :portal_home
  end

	def portal_copyright portal
		%( 	<div class="copyright">
				<a href="https://www.freshworks.com/freshdesk/" target="_blank"> #{ I18n.t('footer.helpdesk_software') } </a>
				#{ I18n.t('footer.by_freshdesk') }
			</div> ) unless portal.paid_account
	end

	def link_to_cookie_law portal
		%(	<a href="https://support.freshservice.com/support/solutions/articles/238944-freshservice-cookies" target="_blank" class="cookie-link"
				title="#{ I18n.t('portal.cookie.why_we_love_cookies') }">
				#{ I18n.t('portal.cookie.cookie_policy') }
			</a> ).html_safe
	end

	def link_to_privacy_policy portal
		%(	<a href="https://www.freshworks.com/freshdesk/privacy" target="_blank" class="privacy-link">
				#{ I18n.t('portal.cookie.privacy_policy') }
			</a>) if(!portal.paid_account && ["user_signup", "user_login", "submit_ticket", "profile_edit"].include?(portal['current_page']))
	end

	def widget_option type
		true
	end

	def helpdesk_ticket_values(field,params = {})
		unless params.blank?
			params = params[:helpdesk_ticket]
			if params[:ticket_body_attributes] and params[:ticket_body_attributes][field.field_name]
				params[:ticket_body_attributes][field.field_name]
			elsif params[:custom_field] and params[:custom_field][field.field_name]
				if field.field_type == "nested_field"
					field_value = { :category_val => "#{params[:custom_field][field.field_name]}",
					                :subcategory_val => "#{params[:custom_field][field.nested_ticket_fields.first.field_name]}",
					                :item_val => "#{params[:custom_field][field.nested_ticket_fields.last.field_name]}" }
				else
					params[:custom_field][field.field_name]
			    end
			else
				params[field.field_name]
			end
    	end
	end

	def is_num?(str)
		Integer(str || "")
	rescue ArgumentError
		false
	else
		true
	end

	def back_to_agent_view
    _output = []
    if @agent_actions.present? && current_user && current_user.agent?
      _output << %( <div class="helpdesk_view">)
      _output << %( <div class="agent_view"> <i class='icon-agent-actions'></i> </div> )
      _output << %( <div class="agent_actions hide">)
      _output << %( <div class="action_title">Agent Actions</div>)
      @agent_actions.each do |action|
        _output << %( <a class="agent_options" href="#{action[:url]}">
                        <i class='icon-agent-#{action[:icon]}'></i> #{action[:label]}
                    </a>)
      end
      _output << %( </div></div>)
    end
    _output.join("").html_safe
  end

	def ticket_attachemnts ticket
		output = []

		if(ticket.attachments.size > 0 or ticket.cloud_files.size > 0)
			output << %(<div class="cs-g-c attachments" id="ticket-#{ ticket.id }-attachments">)
			output << %(<div class="attachments-wrap clearfix" data-field-section="attachment_ids">
          			<div class="attachment-info-wrapper">
					<span><strong>#{pluralize(ticket.attachments.size + ticket.cloud_files.size, t('attachment'), t('attachments'))}</strong></span>)
			output << %(<span class="attachment-tooltip" data-placement="right" title="#{t('helpdesk.tickets.attachments_virus_scan_info')}"><i style="color:#999" class="icon-info"></i></span>)
			output <<	%(</div>)
			can_delete = (ticket.requester and (ticket.requester.id == User.current.id) and !ticket.archive_ticket?)

			(ticket.attachments || []).each do |a|
				output << attachment_item(a.to_liquid, can_delete)
			end
			(ticket.cloud_files || []).each do |c|
				output << cloud_file_item(c.to_liquid, can_delete)
			end

			output << %(</div>)
		end
		output.join('').html_safe
	end
 # rubocop:disable Layout/IndentationStyle, Layout/IndentationWidth, Layout/SpaceAroundEqualsInParameterDefault, Cop/CopDisableFinder
	def comment_attachments(comment, module_type='')
		output = []
		generated_doc = []

		note = comment.respond_to?(:source) ? comment.source : comment
		note_attachments = (note.respond_to?(:attachments) ? note.attachments : comment.attachments) || []
		document_attachments = note.respond_to?(:requested_document) ? Array(note.requested_document&.direct_attachment) : []
		note_attachments_count = note_attachments.size
		document_attachments_count = document_attachments.size
		cloud_files_count = (comment.cloud_files || []).size
		total_attachments_count = note_attachments_count + document_attachments_count + cloud_files_count

		if total_attachments_count > 0
			output << %(<div class="cs-g-c attachments" id="comment-#{ comment.id }-attachments">)
			output << %(<div class="attachments-wrap clearfix">
          			<div class="attachment-info-wrapper">
					<span><strong>#{pluralize(total_attachments_count, t('attachment'), t('attachments'))}</strong></span>)
			output << %(<span class="attachment-tooltip" data-placement="right" title="#{t('helpdesk.tickets.attachments_virus_scan_info')}"><i style="color:#999" class="icon-info"></i></span>)
			output <<	%(</div>)

			can_delete = (module_type == 'change'.freeze) ? false : (comment.user and (comment.user.id == User.current.id) and !comment.note_ticket.archive_ticket?)

			note_attachments.each do |attachment|
				output << attachment_item(attachment.to_liquid, can_delete)
			end

			document_attachments.each do |attachment|
				generated_doc << generated_document_item(attachment.to_liquid)
			end

			(comment.cloud_files || []).each do |c|
				output << cloud_file_item(c.to_liquid, can_delete)
			end

			output << %(</div>)
		end
		output.concat(generated_doc)
		output.join('').html_safe

	end
 # rubocop:enable Layout/IndentationStyle, Layout/IndentationWidth, Layout/SpaceAroundEqualsInParameterDefault, Cop/CopDisableFinder
	def attachment_item attachment, can_delete = false
		output = []

		output << %(<div class="attachment">)
		output << %(<a href="#{attachment.delete_url}" data-method="delete" data-confirm="#{I18n.t('attachment_delete')}" class="delete mr5"></a>) if can_delete

		output << default_attachment_type(attachment)

		output << %(<div class="attach_content">)
		output << %(<div class="ellipsis">)
		output << %(<a href="#{attachment.url}" class="filename" target="_blank">#{ h(attachment.filename) } </a>)
		output << %(</div>)
		output << %(<div>(#{  attachment.size  }) </div>)
		output << %(</div>)
		output << %(</div>)

		output.join('').html_safe
	end

	def cloud_file_item cloud_file, can_delete = false
		output = []
    logo_file_name = AssetHelper.get_presigned_asset_file_name("#{cloud_file.provider}_big.png")

		output << %(<div class="attachment">)
		output << %(<a href="#{cloud_file.delete_url}" data-method="delete" data-confirm="#{I18n.t('attachment_delete')}" class="delete mr5"></a>) if can_delete

    output << image_tag(AssetHelper.cdn_url("assets/#{logo_file_name}"))

		output << %(<div class="attach_content">)
		output << %(<div class="ellipsis">)
		output << %(<a href="#{cloud_file.url}" class="filename" target="_blank">#{ h(cloud_file.filename) } </a>)
		output << %(<span class="file-size cloud-file"></span>)
		output << %(</div>)
		output << %(</div>)
		output << %(</div>)

		output.join('').html_safe
	end

	def default_attachment_type(attachment)
		output = []
		filetype = attachment.filename.split(".")[-1] || ""
		output << %(<div class="attachment-type">)
		if filetype.present? && filetype.size <= 4
			output << %(<span class="file-type"> #{ filetype } </span> )
		else
			output << %( <span> </span> )
		end
		output << %(</div>)
	    output.join('')
	end

	def page_tracker
		case @current_page_token
		when "article_view"
			"<img src='#{hit_support_solutions_article_path(@article)}' />".html_safe
		else
			""
		end
	end

	# rubocop:disable Style/HashSyntax
	def filter_for_announcements portal
		output = []
		output << %(<div class="announcements">)
		output << %(<div class='announcement_container'>)

		announcements = portal.portal_announcements
		announcement_count = announcements.size
		if announcement_count < 1
			output << %(<div class="no_data"> #{I18n.t('announcement.no_info')} </div>)
		else
			announcements.each_with_index do |announcement, index|
				title = truncate(announcement[:title], 70)
				output << %(<div id='announcement_#{index+1}' class='announcement_cls hide'>)
				output << %(  <div class='announcement_title'> <a href='#{announcement[:url]}'>#{title}</a> </div>)
				output << %(  <span class='announcement_time'> #{formated_date(announcement[:time], {:format => :short_day_separated,
					:include_year => true})} </span>)
				output << %(</div>)
			end
			output << %(</div> )
			output << %(<div> )
			output << %(<span class="pull-left"> <a href=')
			output << portal['show_announcements_url']
			output << %('>View All</a> </span>)
			output << %(<span class='pull-right'>)
			output << %(<a id='prev_announcement' title='Previous' class='icon-arrow-left-2 tooltip announcement_nav'>&nbsp;</a>)
			output << %(<a id='next_announcement' title='Next' total_count='#{announcement_count}' class='icon-arrow-right-2 tooltip announcement_nav'>&nbsp;</a>)
			output << %(</span>)
			output << %(<div class='clear'></div> )
			output << %(</div> )
			output << %(<script type="text/javascript">)
			output << %(  var total_count = #{announcement_count};)
			output << %(  jQuery('#announcement_1').removeClass('hide');)
			output << %(  jQuery('#prev_announcement').addClass('disabled');)
			output << %(  if(total_count <= 1){ jQuery('#next_announcement').addClass('disabled'); } )
			output << %(</script>)
		end
		output << %(</div> )
		output
	end

	def filter_for_announcements_new portal
		output = []
		announcements = portal.portal_announcements(limit: 3)
		if announcements.present?
			announcements.each_with_index do |announcement, index|
				title = truncate(announcement[:title], 70)
				output << %(<div id='announcement_#{index+1}' class="clearfix">)
				output << %(<i class='icon-arrow-left2 show-in-mobile'></i>)
				output <<%(<div>)
				output << %(  <p> <a href='#{announcement[:url]}'>#{h title}</a> </p>)
				output << %(  <p class='time'> #{formated_date(announcement[:time], {:format => :short_day_separated,
					:include_year => true})} </p>)
				output << %(</div>)
				output << %(<i class='icon-arrow-right2 show-in-mobile'></i>)
				output << %(</div>)
			end
		end
		output.join()
	end
	# rubocop:enable Style/HashSyntax

	def filter_for_articles portal
		output = []
		articles = portal.portal_popular_articles
		if articles.present?
			output << "<div class='popular-solutions'>"
			output << "<h3 class='pull-left heading'>#{I18n.t('portal.popular_solutions')}</h3>"
			output << "#{link_to t('portal.view_all_articles'), portal['support_solutions_url'], :class => 'pull-right'}"
			output << "<ul>"
			articles.each do |article|
				output << "<li><i class='new_file_icon'></i><span class='text-ellipsis'>#{link_to article[:title], article[:url], :target => article[:target]}</span></li>"
			end
			output << "</ul>"
			output << "</div>"
		end
		output.join()
	end

  def ci_fields(ticket_form)
    fields = "<div class='control-group' id='ci_list_drop'>"
    fields << "<label class='control-label'>"
    fields << t("itil.ticket.attach_asset")
    fields << "</label><div class='controls'>"
    fields << eval("ticket_form.fields_for :cmdb_requests_attributes do |ticket_request|
                ticket_request.select(:item_ids, '<option value="">...</option>'.html_safe << options_for_select(@ticket.requester && @ticket.requester.config_items.active.order(:name).collect {|a| [a.name, a.id]}), {}, {:placeholder =>'Choose asset'})
              end")
    fields << "</div></div>"
    fields.html_safe
  end

  def device42_cmdb_fields
    [
      { name: 'asset_ids', id: 'helpdesk-ticket-cmdb-assets' },
      { name: 'device_ids', id: 'helpdesk-ticket-cmdb-devices' },
      { name: 'resource_ids', id: 'helpdesk-ticket-cmdb-resources' },
      { name: 'businessapp_ids', id: 'helpdesk-ticket-cmdb-services' }
    ]
  end

  def filter_for_popular_services portal
  	output = ""
  	if portal.support_service_catalog_feature? && portal.popular_services.present?
  		output << %(<div class="popular-services">)
  		output << %(<h3 class="pull-left heading">#{I18n.t('portal.popular_services')}</h3>#{link_to I18n.t('portal.view_all_services'), portal['service_catalog_items_url'], :class => "pull-right"}<ul>)
  		portal.popular_services.each do |item|
  			output << %(<li><i class="icon-ticket pull-left"></i><a href="#{portal.portal_service_item_url(item[:display_id])}"><span class='pull-left text-ellipsis'>#{item[:name]}</span><span class='pull-right toggledisplay'>#{I18n.t('portal.request_popular_services')}</span></a></li>)
  		end
  		output << %(</ul></div>)
  	end
  	output.to_s.html_safe
	end

	def ticket_date_format ticket
		I18n.t('ticket.portal_created_on_same_user', date: formated_date(ticket.created_on)).html_safe
	end

	def portal_copyright_new portal
		%( 	<div class="copyright">
			<a href="https://www.freshworks.com/freshservice/" target="_blank" rel="nofollow"> #{ I18n.t('footer.helpdesk_software') } </a>
			<span>#{ I18n.t('footer.by_freshdesk') }</span>
			<span>&nbsp;</span>
			</div> ) unless portal.paid_account
	end

	def link_to_privacy_policy_new portal
		%(<div class="copyright privacy_link"><a href="https://www.freshworks.com/freshservice/privacy/" target="_blank">#{ I18n.t('portal.cookie.privacy_policy') }</a></div>) if(!portal.paid_account && %w(user_signup, user_login, submit_ticket, profile_edit).include?(portal['current_page']))
	end

	def link_to_cookie_law_new portal
		%(<div class="copyright">
			<a href="https://support.freshservice.com/support/solutions/articles/238944-freshservice-cookies" target="_blank" class="cookie-link"
				title="#{ I18n.t('cookie.why_we_love_cookies') }" rel="nofollow">
				#{ I18n.t('cookie.cookie_policy') }
			</a></div>).html_safe
	end

	def truncate_content(content, content_length)
	  truncate(content, content_length)
	end

	def user_notification_prefs
    user_notification_prefs = [{ text: "service_request_approval", default: true },
                               { text: "ticket_created", default: false },
                               { text: "public_note_created", default: true },
                               { text: 'ticket_status_updated', default: true },
                               { text: 'ticket_shared', default: true }]
    user_notification_prefs.insert(1, { text: "change_request", default: true }) if (current_account.features_included?(:itil_modules))
    user_notification_prefs.insert(1, { text: 'change_request_decision', default: false }) if current_account.features_included?(:itil_modules) && current_account.portal_config?(:request_for_change) && current_user && current_user.user_allowed_req_groups?
    user_notification_prefs.insert(-1, {text: "discussion_on_assigned_task", default: true}, {text: "discussion_on_mentioned_task", default: true}) if current_user.access_new_gen_pm?
    user_notification_prefs.filter! { |item| AgentConstants::BUSINESS_AGENT_ALLOWED_IRIS_NOTIFS.include?(item[:text].to_sym) } if User.current.business_agent?

    if current_account.support_v2_enabled? && current_account.journeys_enabled?
      Journeys::Util.iris_notifications_for_requesters.each do |key|
        user_notification_prefs << { text: key.to_s, default: true }
      end
    end

    user_notification_prefs
  end

	def topic_brief topic
		%(#{I18n.t('portal.topic.topic_brief', :user_name => h(topic.user.name), :created_on => time_ago(topic.planned_start_date))})
	end

  def asset_path_list
    @@_asset_path_list ||= begin
      Dir.glob("#{Rails.root}/public/images/portal_v2/*.*").each_with_object({}) do |image, hash|
        name = image.split('/').last
        hash[name] = asset_path("portal_v2/#{name}")
      end
    end
  end

  def custom_value(val)
    CustomTranslate.label(val)
  end

	def get_user_profile(user)
		{
		  'profile_url' => user.nil? ? nil : user.avatar_url_with_expiry(:thumb),
		  'name' => user.nil? ? 'Deleted'.freeze : user.name
		}
	end

	# rubocop:disable Cop/CopDisableFinder, Layout/IndentationStyle, Layout/IndentationWidth
	def itildesk_branch
		$itildesk_branch.to_s
	end

	def mfe_registry_url
		version = BaseRedis.get_key(Redis::RedisKeys::VA_MFE_VERSION) || 'MFEV1'
		"#{VAOnPortalConfig[:freddy_agent][:registry_url]}?tag_name=#{itildesk_branch}&version=#{version}&q="
	end

	def bot
		@bot ||= current_account.chatbot_setting
	end

	def rts_token
		JWT.encode({accId: bot.rts_account_id, userId: rts_user_id}, bot.rts_key)
	end

	def rts_user_id
		current_user ? "va-on-portal-#{current_user.id}" : SecureRandom.uuid
	end

	def rts_config
		if bot.nil?
			Rails.logger.warn("[VA Portal] chatbot_setting is nil for account #{current_account.id}")
			return sanitize_json({})
		end

		sanitize_json({token: rts_token, accountId: bot.rts_account_id,
			url: ConvUiConfig['rts_url'],
			userId: rts_user_id,
			channelName: "fs_va_on_portal_#{current_user.id}_#{current_account.id}_#{SecureRandom.uuid}"})
	end
	 # rubocop:enable Cop/CopDisableFinder, Layout/IndentationConsistency, Layout/IndentationStyle, Layout/IndentationWidth

  private

    def sanitize_json(payload)
      json_escape(payload.to_json.html_safe)
    end

		def portal_preferences
			@_portal_preferences ||= begin
				preferences = current_portal.template.preferences
				preferences = current_portal.template.get_draft.preferences if preview? && current_portal.template.get_draft
				preferences || []
			end
		end

		def preview?
			current_portal.preview?
		end

		def link_args_to_options(args)
	      link_opts = {}
	      [:label, :title, :id, :class, :rel].zip(args) {|key, value| link_opts[key] = h(value) unless value.blank?}
	      link_opts
		end

		def paragraph_element(field, field_name, field_value, object_name, html_opts, element_class)
			is_mini_para = field.mini_para_field?
			element_class += ' para-mini' if is_mini_para
			element = text_area(object_name, field_name, {class: element_class + ' span12', value: field_value, rows: 6, "data-field-name": field_name}.merge(html_opts))
			is_mini_para ? element + content_tag(:div, content_tag(:span, field_value.length, class: 'current-count') + " / #{Import::CustomField::MAX_LENGTH_MINI_PARAGRAPH}", class: 'para-count') : element
		end

	  def default_esm_info
	  	{
	  		single_workspace: Workspace.single_workspace_mode,
	  		primary_ws_id: Workspace.primary_workspace_display_id,
	  		global_ws_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
	  	}
	  end

	  def export_ticket_workspace_fields
	  	export_workspace_fields = current_account.account_additional_settings_from_cache.additional_settings[:export_workspace_fields]
	  	export_workspace_fields || current_account.ticket_fields.workspace_field.first.visible_in_portal
	  end

	  def multi_workspace_esm_info
	  	return default_esm_info unless export_ticket_workspace_fields
	  	default_esm_info.merge({
	  		export_ticket_workspace_fields: true,
	  		workspace_name_map: Hash[current_account.workspaces.visible.map { |ws| [ws.display_id, ws.name] }]
	  	})
	  end

	  def esm_info
	  	Workspace.multi_workspace_mode? ? multi_workspace_esm_info : default_esm_info
	  end

    def generated_document_item(attachment)
      output = []
      output << %(<div class="generated-document #{attachment.active ? '' : 'expired' }"><div class="generated-doc-title"><strong>#{I18n.t('portal.tickets.requested_document')} - (#{attachment.requested_item_name})</strong></div>)
      output << %(<div class="attachment">)
      attachment_type = attachment.active ? default_attachment_type(attachment) : expired_attachment_type(attachment)
      output << attachment_type
      output << %(<div class="attach_content">)
      output << %(<div class="ellipsis">)
      output << %(<a href="#{attachment.active ? attachment.url : 'javascript:void(0);'}" class="filename" target="#{attachment.active ? '_blank' : '_self' }">#{ h(attachment.filename) } </a>)
      output << %(</div>)
      output << %(<div class="last-updated">#{ I18n.t('portal.tickets.requested_document_last_updated', last_updated: attachment.last_modified_at).html_safe } </div> )
      output << %(</div>)
      output << %(</div>)
      if !attachment.active
        output << %(<div class="expire-info-note">
          <i class="ficon-info-small"></i><span>#{I18n.t('portal.tickets.expired_document_template')}</span>
          </div>)
      end
      output << %(</div>)
      output.join('').html_safe
    end

    def expired_attachment_type(attachment)
      output = []
      output << %(<div class="attachment-type">)
      output << %(<span class="file-type expired"> #{I18n.t('expired')} </span> )
      output << %(</div>)
      output.join('')
    end
end
