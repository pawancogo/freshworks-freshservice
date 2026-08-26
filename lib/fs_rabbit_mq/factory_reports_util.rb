#Brought this is separate module so that FsRabbitMq and RabbitMq publisher can reuse.
# Later when both publishers are combined(re-factored), can be brought user reports_util.rb hood
module FsRabbitMq::FactoryReportsUtil
  MULTISELECT_CHANGES = [:multi_select_changes]
  SQS_DELAY_SECONDS = 30

  def can_send_factory_reports? model,publish_action
    is_factory_reports_fit?(model) && is_valid_change?(publish_action)
  end

  def is_factory_reports_fit? model
    (Account.current.access_analytics? || Account.current.features_included?(:factory_reports)) &&
     FsRabbitMq::Constants::FACTORY_REPORT_MODULES.include?(model.to_sym)
  end

  def is_valid_change? publish_action
    mq_factory_reports_valid(publish_action)
  end

  def construct_factory_reports_msg model,publish_action 
    {  
      account_id:         Account.current.id,
      module_name:        POLYMORPHIC_MODELS.include?(model) ? polymorphic_model(model) : get_module_name(model),
      item_object_id:     get_item_object_id(model),
      publish_action:     publish_action,
      model_changes:      construct_model_changes(model),
      action_epoch:       Time.zone.now.to_f
    }
  end

  def construct_model_changes(model)
    # temp code to ignore change multiselect model changes
    return @model_changes unless model.eql?('change')
    change_ms_fields = Account.current.change_multi_select_fields_from_cache.values.map(&:column_name)
    model_changes_except = change_ms_fields | MULTISELECT_CHANGES
    return @model_changes.except(*model_changes_except)
  end

  def get_item_object_id model
    case model
    when :ticket_state
      self.ticket_id
    when :note
      note_obj = nil
      if model.eql?(:note)
        note_obj = self
        return unless notable_type.eql?(Itil::FactoryReports::Transform::Constants::TICKET_MODEL)
      else
        note_obj = self.note
        return unless note_obj.notable_type.eql?(Itil::FactoryReports::Transform::Constants::TICKET_MODEL)
      end
      note_obj.try(:notable_id)
    else
      self.id
    end
  end

  def is_ticket_obj? model
    [:ticket_state,:note,:schema_less_note].include?(model)
  end

  def get_module_name model
    is_ticket_obj?(model) ?  :ticket : model
  end

  def polymorphic_model model
    assoc_model = Itil::FactoryReports::Transform::Constants::POLY_MODEL_BY_CLASSNAME[self.send(POLYMORPHIC_COLUMN_NAME[model])]
    assoc_model.to_s + "_" + model
  end

  POLYMORPHIC_MODELS = ["tag_use", "status", "cmdb_request", "approval"]
  POLYMORPHIC_COLUMN_NAME = {
    "tag_use"       =>  "taggable_type",
    "status"        =>  "custom_field_type",
    "cmdb_request"  =>  "requestable_type",
    "approval"      =>  "approvable_type"
  }
end