# frozen_string_literal: true
module ApiIntegrations
  class ApplicationWidgetValidation < ApiValidation
    attr_accessor :app_name, :module_id, :item_id, :page_key

    validates :page_key, required: true, data_type: { rules: String }, custom_inclusion: { in: ApiIntegrations::WidgetConstants::WIDGET_APPS_LIST.keys }, if: -> { @action == 'list_apps' }

    validates :module_id, custom_numericality: { only_integer: true, greater_than: 0 }, custom_inclusion: { in: ApiIntegrations::WidgetConstants::MODULE_NAME_BY_ID.keys }, if: -> { @action == 'widget' }
    validates :item_id, custom_numericality: { only_integer: true, greater_than: 0 }, if: -> { @action == 'widget' }
    validates :app_name, required: true, data_type: { rules: String }, custom_inclusion: { in: Integrations::Constants::WIDGET_APPS }, if: -> { @action == 'widget' }

    validate :validate_app_name, if: -> { @action == 'widget' && errors[:app_name].blank? && errors[:module_id].blank? }

    private

    def validate_app_name
      module_name = "#{ApiIntegrations::WidgetConstants::MODULE_NAME_BY_ID[module_id].singularize}_details"
      errors.add(:app_name, I18n.t('validation.invalid_value')) if ApiIntegrations::WidgetConstants::WIDGET_APPS_LIST[module_name].exclude?(app_name)
    end
  end
end
