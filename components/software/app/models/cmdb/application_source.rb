# frozen_string_literal: true
class Cmdb::ApplicationSource < Itil::FieldChoice
	include RedisDisplayId::Enabler
  include ::UtilityConcerns::CentralService

  BEGIN_CHOICE_ID = 0

	validates_length_of :value, in: 1..50
	validates_presence_of :value, message: I18n.t('source_name_presence')
  
  handle_record_not_unique(index: "index_itil_field_choices_on_acc_id_and_field_type_and_value", message: {
    value: I18n.t("source_name_uniqueness")
  })

	enable_redis_display_id key_proc: Proc.new {"#{$redis_namespace}:#{Redis::RedisKeys.key(:app_source_display_id, Account.current.id)}"}, 
                          column: :choice_id

  default_scope -> { where(field_type: Itil::FieldChoice::FIELD_TYPE[:cmdb_application_source]) }

  central_publishable central_target: :cmdb_application_source, blueprint: Software::ApplicationSourceBlueprint

  private

  def get_max_display_id(column)
    (self.class.maximum(:choice_id) || BEGIN_CHOICE_ID) + 1
  end
end
