# frozen_string_literal: true

class ApplicationBlueprint < Blueprinter::Base
  # Configuration support for blueprints
  class << self
    attr_accessor :configuration

    def configure
      self.configuration ||= OpenStruct.new
      yield(self.configuration) if block_given?
      self.configuration
    end
  end

  # do not add fields to the default view as they're merged at runtime to every view
  # and might cause unexpected issues when we render different views through the central v2 pipeline

  # For handling fields based on the account mode, an account_mode parameter can be passed to the field
  # or association
  #
  # Example:
  # view :sample do
  #   field :msp_only_field, account_mode: :msp
  #   association :itsm_only_association, account_mode: :itsm, blueprint: AssociationBlueprint
  # end

  # bare metal view. Can include meta like id, name useful for rendering as search results or associated objects for private APIs
  view :basic do
    field :id
  end

  # Basic skeleton for central when included as an association to another object
  view :associated_skeleton do
    include_view :basic
    fields :created_at, :updated_at
  end

  # to be used for polymorphic associations only
  view :polymorphic_associated_skeleton do
    include_view :associated_skeleton

    field :_model do |obj|
      obj.central_v2_target
    end
  end

  # Basic skeleton for model properties for central
  # to be built during transaction - to be kept light-weight
  # by default includes associated_skeleton properties
  view :skeleton do
    include_view :associated_skeleton
  end

  # Used for injecting heavy fields like ticket#description, note#body in the BG
  view :central_heavy_fields do
  end

  # associations to be included for default central payload
  view :central_associations do
  end

  view :public_api do
    include_view :skeleton
    include_view :central_heavy_fields
  end

  # To be used for pushing central specific payload
  view :central_skeleton do
    include_view :skeleton
  end

  # To be used for pushing central specific payload which doesn't have any other views included. Add the specific fields that needs to be pushed to central.
  # Example: central_skeleton will render the following
  # { id: 1, created_at: "2023-09-07T12:15:04+05:30", updated_at: "2023-09-07T12:15:04+05:30" }
  # Assuming central_skeleton has updated_at defined as a field, it'll render the following
  # { updated_at: "2023-09-07T12:15:04+05:30" }
  view :central_skeleton_lite do
  end

  private

  def self.feature?(sym)
    Account.current.features_included?(sym)
  end

  def self.features?(arr)
    Account.current.has_features?(arr)
  end

  def self.features_any?(arr)
    Account.current.features_any?(arr)
  end
end
