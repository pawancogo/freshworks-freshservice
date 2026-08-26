# frozen_string_literal: true
module Formserv
  module FormField
	extend ActiveSupport::Concern

	included do
		extend Inherits::Field
	end

	def persisted?
   		true
  	end

  	def dom_type
	    field_type_key = field_type.to_s
	    field_type_key.slice!('custom_')
	    field_type_key == 'dropdown' ? 'dropdown_blank' : field_type_key
 	end

 	def type= value
	    if value.to_i == 0
	      field_type_key = self.class::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN["custom_#{value}".to_sym]
	      value = field_type_key unless field_type_key.blank?
	    end
	    super value
  	end

	def field_type
		self.class::LEGACY_FIELD_TYPE_TOKENS_BY_KEY[type]
	end

	def action
	    nil
	end

	def default_value
	    ''
	end

	def bottom_note
	    ''
	end

	def ui_choices
	     @ui_choices ||= admin_choices.collect { |c| [CGI.unescapeHTML(c[:value]), c[:value].to_sym] }
	end

	def admin_choices
	    choices.collect do |choice|
	      { :id       => choice.id,
	        :name     => choice.value,
	        :value    => choice.value,
	        :position => choice.position,
	        :_destroy => choice._destroy
	      }
	    end
	end

	def required_for_agent
	    self.required
	end

	def validate_static_rich_text_field
       max = Catalog::ItemFormField::STATIC_RICH_TEXT_FIELD_LIMIT
       onboarding_forms = @parent_form.fields
       onboarding_forms.each do |form|
          content_count = form.fields.count { |x| x.content_field? && !x.deleted }
          errors.add(:base, I18n.t('itil.field_templates.limit_reached')) if content_count > max
       end
    end

	def nested_choices
		return [] unless dependent?
		level_2 = self.fields.first
		level_3 = level_2.fields.first
		self.choices.collect { |c| 
		  [c.value, sub_picklist_values(level_2,c.dependent_ids[:choice]).collect{ |sub_c| 
		    [sub_c.value, sub_picklist_values(level_3,sub_c.dependent_ids[:choice]).collect{ |i_c| 
		      i_c.value
		    }]
		  }.to_h]
		}.to_h
  	end
  
  	def choices_list 
	    return [] if dependent?
	    self.choices.map(&:value)
  	end

  def choices_hash
	  case field_type
	    when 'custom_dropdown' then
		  picklist_values.each_with_object({}) { |c, hash| hash[c.value] = c.value }
		when 'custom_multi_select_dropdown' then
		  choices.each_with_object({}) { |c, hash| hash[c.id] = c.value }
		when 'nested_field' then
		  choices.each_with_object({}) { |c, hash| hash[c.value] = c.value }
		else
		  {}
	  end
	end

  	def nested_fields
	    return [] unless dependent? 
	    level_2 = self.fields.first
	    nested_fields = [level_2] 
	    level_3 = level_2.fields.first
	    nested_fields << level_3 if level_3
	    nested_fields
  	end

  	def nested_level
      return unless dependent?
      return 1 unless parent_id && parent_field.dependent?
      parent_field.nested_level + 1
    end


  	def date_only?
        field_options["date_only"] == "true"
  	end

  	def sub_picklist_values field, dep_ids
        field ? (field.choices.select {|choice| dep_ids.include?(choice.id) }) : []
  	end

  	def dropdown?
      type == self.class::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown]
    end

  def rich_text_field?
    type == self.class::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_rich_text]
  end

  def hard_delete(params)
    params.merge!(field_id: id, column_name: column_name)
    SidekiqWorker.enqueue(FormservFields::NullifyFormservFieldValue, params)
  end

	def section_for(field_value)
		return [] unless field_options[:isSection].present?
		return [] unless choices_list.include?(field_value)
		indexed_fields = fields.index_by(&:id)
		section_field_ids = choices.detect { |choice| choice.value == field_value }&.dependent_ids&.dig(:field) || []
		indexed_fields.values_at(*section_field_ids).compact
  end
  end
end
