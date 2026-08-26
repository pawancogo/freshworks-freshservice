# frozen_string_literal: true

module Itil::ApiCommonMethods

  ATTACHMENT_RESPONSE = {
    API_V2_RESPONSE: {
      id: :id, name: :content_file_name, attachment_url: :attachment_url_for_api, content_type: :content_content_type, created_at: :created_at, updated_at: :updated_at
    },
    API_V1_RESPONSE: {
      id: :id, content_content_type: :content_content_type, content_file_name: :content_file_name, content_file_size: :content_file_size
    }
  }

  def custom_fields_hash(options)
    custom_fields_hash = {}
    fields ||= (options[:select_fields] & custom_fields)
    fields.each do |cf|
      value = custom_field_values(:value, true)[cf.to_s]
      value = CustomTranslate.label(value) if options[:custom_translate] && !cf.to_s.starts_with?(Import::CustomField::PREFIX_KEY_FIELDS['custom_multi_select_dropdown'])
      custom_fields_hash[cf] = value
    end
    custom_fields_hash
  end

  def custom_field_via_mapping
    return nil unless custom_field
    @custom_field ||= custom_field_values_for_api
  end

  def custom_field_via_mapping_with_category
    return custom_field_values_for_api unless account.features_included?(:default_category)
    category_mapping = TicketConstants::CATEGORY_FIELDS.inject({}) {|h,column| h[column.to_s] = read_attribute(column); h }
    custom_field_via_mapping ? custom_field_values_for_api.merge(category_mapping) : category_mapping
  end

  def planning_reason
    planning_reason ={}
    planning_arr = @mod_type.eql?("Change") ? Account.current.change_planning_fields_from_cache.select { |x| x.is_default_field? }.map(&:name) : Itil::ApiItilConstants.const_get("#{@mod_type.upcase}_PLANNING_FIELDS").first
    planning_arr.each do |plan|
      plan = plan.first if plan.is_a?(Array)
      parent_assoc = Itil::ApiItilConstants::PARENT_MAPPING[@mod_type.upcase]
      p_plan = Account.current.send(parent_assoc).includes(plan.to_sym).where(display_id: self.display_id).first.public_send(plan)
      unless p_plan.nil?
        if @mod_type.eql?("Problem")
          planning_reason[plan.to_sym] = {description: p_plan.description_html.chomp, description_text: p_plan.description} if p_plan.present?
        else
          planning_reason[plan.to_sym] = {description_html: p_plan.description_html.chomp, description_text: p_plan.description} if p_plan.present?
        end
        # planning_reason[plan.to_sym][:attachments] = planning_attachments(safe_send(plan)).count if p_plan.present? && @mod_type.eql?("Problem")
        Itil::ApiItilConstants::CHANGE_SANITIZED_PLANNING_FIELDS.each do |key,val|
          planning_reason[(key.to_sym)] = planning_reason.delete(val.to_sym)  if planning_reason.key?(val.to_sym)
        end
      end
    end
    if @mod_type.eql?("Change")
      planning_reason[:custom_fields] = {}
      change_analysis_plans.each do |plan| planning_reason[:custom_fields][plan.field_display_name] = {description_text: plan.description, description_html: plan.description_html} end
    end
    planning_reason
  end

  def planning_fields # used in change nmobile v1 response
    cpf = []
    @api_v1 = true
    workspace.change_planning_fields_from_cache.each do |field|
      planning_field_obj = safe_send(field.name)
      cpf.push({id: field.id,
                freeze_config_id: field.lock_field_id,
                name: field.name,
                label: field.label,
                description: planning_field_obj&.description,
                description_html: planning_field_obj&.description_html,
                attachments: planning_attachments(planning_field_obj)})
    end
    cpf
  end

  def custom_date_iso_fields
    date_fields = {}
    custom_field_values = self.custom_field_values
    Account.current.safe_send("#{module_type}_fields").custom_date_fields.each do |custom_field|
      field_name = custom_field.name[0..custom_field.name.rindex('_') - 1]
      date_fields["#{field_name}_iso_#{Account.current.id}"] = custom_field_values[custom_field.name]
    end
    return date_fields
  end

  def watcher_ids
    watchers.map(&:user_id)
  end

  private

  def planning_attachments(plan)
    if plan&.attachments.present?
      plan_attach = plan.attachments
      attach = plan_attach.each_with_object([]) do |field, arr|
        arr.push(attachment_response(field))
      end
      attach
    else
      []
    end
  end

  def attachment_response(field)
      # used in change nmobile v1 response
      attach_resp = @api_v1 ? ATTACHMENT_RESPONSE[:API_V1_RESPONSE] : ATTACHMENT_RESPONSE[:API_V2_RESPONSE]
      attach_resp.each_with_object({}) { |(k, v), h| h[k] = field.safe_send(v.to_s) }
  end
end
