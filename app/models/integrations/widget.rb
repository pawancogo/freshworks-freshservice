class Integrations::Widget < ApplicationRecord
  self.primary_key = :id
  belongs_to :application, :class_name =>'Integrations::Application'
  serialize :options, Hash
  include Integrations::WidgetCore
end
