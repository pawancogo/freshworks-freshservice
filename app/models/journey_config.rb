# frozen_string_literal: true
class JourneyConfig < ApplicationRecord
  include Tableless
  include ::UtilityConcerns::CentralService
  include JourneyModelMethods

  attribute :id, :big_integer
  attribute :journey_id, :big_integer
  attribute :account_id, :big_integer
  attribute :name, :string
  attribute :title, :string
  attribute :description, :string
  attribute :status, :string
  attribute :journey_type_id, :integer
  attribute :created_at, :datetime
  attribute :updated_at, :datetime

  belongs_to_account

  def self.build(ids = nil)
    ids = Array(ids)
    Journeys::JourneyService.new.journey_config_objects_response(ids)
  end
end
