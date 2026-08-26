# frozen_string_literal: true
module Cmdb
  class ConfigItemSource < Itil::FieldChoice
    include RedisDisplayId::Enabler
    include ::UtilityConcerns::CentralService

    validates_presence_of :value, message: I18n.t('source_name_presence')

    handle_record_not_unique(index: 'index_itil_field_choices_on_acc_id_and_field_type_and_value', message: {
      value: I18n.t('source_name_uniqueness')
    })

    enable_redis_display_id key_proc: Proc.new { "#{$redis_namespace}:#{Redis::RedisKeys.key(:ci_source_display_id, Account.current.id)}" },
                            column: :choice_id

    default_scope -> { where(field_type: Itil::FieldChoice::FIELD_TYPE[:cmdb_config_item_source]) }

    central_publishable central_target: :cmdb_config_item_source, blueprint: Asset::ConfigItemSourceBlueprint

    private

    def get_max_display_id(column)
      self.class.maximum(:choice_id).to_i + 1
    end
  end
end
