# frozen_string_literal: true

class ServiceBot::TaskModuleBlueprint < Blueprinter::Base
  include ServiceBot::Constants

  view :base do
    field(:taskType) { |obj| obj.task_type || 'continue' }
  end

  view :card_response do
    include_view :base
    field(:type) { |_| 'ADAPTIVE CARD' }
    field(:meta) { |obj| TASK_ACTION_VS_POPUP_SIZE[obj.task_action] }
    field(:template) { |obj| ServiceBot::Template.new(template: obj.template).call }
    field(:values) do |obj|
      {
          account_domain: "https://#{Portal.current.host}",
          message: obj.message,
          translations: obj.translations
      }.merge(obj.values || {})
    end
  end

  view :text_response do
    field(:type) { |_| 'TEXT' }
    field :message, name: :text
  end
end
