# frozen_string_literal: true

class ApplicationRecord < ActiveRecord::Base
  require 'freshservice_sdk'
  self.abstract_class = true

  # MSP model mixins
  include FreshserviceSdk::Msp::Model::Callbacks
  include FreshserviceSdk::Msp::Model::Validations
  include FreshserviceSdk::Msp::Model::StrategicScope

  def transaction_type
    [:create, :update, :destroy].find { |action| transaction_include_any_action?([action]) }
  end
end
