# frozen_string_literal: true
module TimestampFieldsValidationConcern
  extend ActiveSupport::Concern

  included do
    attr_accessor :created_at, :updated_at

    validates :created_at, :updated_at, date_time: { message: :invalid_date_params, code: :invalid_date_params }, on: :create
  end
end
