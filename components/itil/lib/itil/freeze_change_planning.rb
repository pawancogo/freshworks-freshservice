module Itil::FreezeChangePlanning

  def verify_change_freeze
    return if !@item.is_a?(Itil::Change) || @_params[:skip_lifecycle_validation]
    return unless @_params[:planning_fields].present? || request.content_mime_type&.ref.eql?(:multipart_form)
    curr_freeze_prop = @item.get_frozen_fields
    planning_fields = @item.workspace.change_planning_fields_from_cache
    change_params = get_change_params if @_params[:change]
    if request.content_mime_type&.ref.eql?(:json)
      @_params[:planning_fields].each do |key, value|
        cust_change_planning = {}.tap{|h| planning_fields.each{|x| h[x.field_display_name] = x.id}}
        field_name = Itil::ApiItilConstants::CHANGE_SANITIZED_PLANNING_FIELDS[key]
        field_name = key if field_name.nil?
        if key.eql?("custom_fields")
          value.keys.each do |field|
            is_frozen = curr_freeze_prop.include?(cust_change_planning[field])
            render_request_error(:change_lifecycle_error, 400) and return if is_frozen
          end
        else
          is_frozen = curr_freeze_prop.include?(Itil::ChangeConstants::ASSOCIATION_FREEZE_CONFIG[field_name.to_sym])
          render_request_error(:change_lifecycle_error, 400) and return if is_frozen
        end
      end
    elsif request.content_mime_type&.ref.eql?(:multipart_form) && change_params.present?
      cust_change_planning = {}.tap { |h| planning_fields.each { |x| h[x.name] = x.id } }
      change_params.keys.each do |field|
        render_request_error(:fields_lock_error, 400, field: field) and return if field.eql?('attachments') && @item.description_locked?
        field = field.gsub('_attachments', '')
        is_frozen = curr_freeze_prop.include?(cust_change_planning[field]) || curr_freeze_prop.include?(Itil::ChangeConstants::ASSOCIATION_FREEZE_CONFIG[field.to_sym])
        render_request_error(:change_lifecycle_error, 400) and return if is_frozen
      end
    else
      field_name = Itil::StateTransitionUtils::PLANNING_FIELDS_OPTIONS[params[:type].to_sym]
      #TODO-Jahir Need to handle custom planning section fields here
      is_frozen = curr_freeze_prop.include?(Itil::ChangeConstants::ASSOCIATION_FREEZE_CONFIG[params[:type].to_sym])
      handle_response(I18n.t("change_lifecycle.frozen_field_error", field: I18n.t(field_name))) and return if is_frozen
    end
  end

  private

  def get_change_params
    params_hash = @_params[:change].dup
    params_hash[:attachments] = @attachments if @attachments
    params_hash
  end
end
