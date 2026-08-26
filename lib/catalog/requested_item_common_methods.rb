module Catalog::RequestedItemCommonMethods
  include FormatDates
  include LookupFields::Constants
  include LookupFields::HandlerMethods

	def construct_ticket_subject(requester, requested_for, item, item_values)	
		if item_values[:requested_item_value_attributes] && item.subject.include?("custom_field")
      ParamsHelper.convert_values_to_ids(item, item_values[:requested_item_value_attributes], true)
		  item_values[:requested_item_value_attributes] = valid_fields_hash(item_values[:requested_item_value_attributes])
		  custom_field_hash = {}.tap { |hsh| item_values[:requested_item_value_attributes].each { |key, val|  hsh[strip_item_id(key)] = val.is_a?(Array) ? val.join(',') : val } }
		  custom_field_hash = change_checkbox_and_date_values(custom_field_hash,item_values[:requested_item_value_attributes].keys,item)
      item.fields.each do |field|
        set_placeholder_value(custom_field_hash, field) if field.lookup_field? || field.multi_lookup_field?
        if field.has_section?
          field.fields.each do |sec_field|
            set_placeholder_value(custom_field_hash, sec_field) if sec_field.lookup_field? || sec_field.multi_lookup_field?
          end
        end
      end
      ParamsHelper.convert_values_to_ids(item, item_values[:requested_item_value_attributes])
    end
		begin
      subject = Liquid::Template.parse(item.subject).render('item' => item, 'requested_for' => "#{requested_for}", 'requestor' => requester, 'contact' => requester, 'custom_field' => custom_field_hash).squish
		rescue
		    subject = I18n.t('support.catalog.request_for').concat("#{requested_for.name} : #{item.name}")
		end
	    subject.truncate(255)
	end

  def set_placeholder_value(custom_field_hash, field)
    stripped_field_name = strip_item_id(field.name)
    if field.multi_lookup_field?
      return [] unless custom_field_hash[stripped_field_name].present?
      choices = custom_field_hash[stripped_field_name].split(',')
	  values = field.bo_lookup? ? bo_source_values(field.bo_id, choices) : LookupFields::ViewHandler.get_datasource_value(field.data_source, choices)
      custom_field_hash[stripped_field_name] = values.map { |val| val[1] }.join(', ')
    else
      custom_field_hash[stripped_field_name] = field.bo_lookup? ? bo_source_values(field.bo_id, custom_field_hash[stripped_field_name].to_i) : LookupFields::ViewHandler.get_datasource_value(field.data_source, custom_field_hash[stripped_field_name].to_i)
    end
  end

	def build_hash(requester, requested_for, subject)
		subject = subject.kind_of?(String) ? CGI.unescapeHTML(subject) : subject
		ticket_hash = {
			requester_id: requester.id,
			subject: subject,
			priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium],
			status: ::Ticket::TicketField::TicketStatus::OPEN,
			service_requested_for: requested_for,
			cc_email: Helpdesk::Ticket.default_cc_hash
		}
	end

  private
  		def change_checkbox_and_date_values( custom_field_hash, param_keys, item )
  			customfields = item.fs_visible_fields.select { |fld|  %w(date checkbox dropdown).include?(fld.col_type) }
  			customfields.each do |customfield|
  				validate_field_values(customfield, custom_field_hash)
  				if customfield.has_section?
	  				customfield.sec_fields.each do |fld|
	  					validate_field_values(fld, custom_field_hash)
	  				end
	  			end
  			end
  			custom_field_hash
  		end

  		def validate_field_values customfield, custom_field_hash 
  			customfieldkey = strip_item_id customfield.name
			case customfield.col_type
				when "checkbox"
					custom_field_hash[customfieldkey] = ActiveModel::Type::Boolean.new.cast(custom_field_hash[customfieldkey]) ? 'Yes' : 'No'
				when "date"
					unless custom_field_hash[customfieldkey].blank?
						date = DateTime.parse(custom_field_hash[customfieldkey])
						custom_field_hash[customfieldkey] = date_in_account_format(date,customfield.is_date_only? ? :short_day_with_week : :short_day_with_time)
					end
			end
  		end

  		def strip_item_id str
		  rindex = str.rindex(/_\d+\z/)  			
		  rindex ? str[0...rindex] : str
  		end

end
