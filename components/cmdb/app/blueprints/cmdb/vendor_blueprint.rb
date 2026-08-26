# frozen_string_literal: true
class Cmdb::VendorBlueprint < ApplicationBlueprint
  view :central_heavy_fields do
    field :description
    field :custom_field_hash_v2, name: :custom_fields
    field :address do |obj|
      obj.address&.address1
    end
  end

  view :skeleton do
    fields :vendor_type, :contact_name, :phone, :mobile, :email
    field :city do |obj|
      obj.address&.city
    end
    field :state do |obj|
      obj.address&.state
    end
    field :country do |obj|
      obj.address&.country
    end
    field :zip do |obj|
      obj.address&.zip
    end
  end

  view :public_api_show do
    include_view :basic
    fields :name, :description, :contact_name, :email, :mobile, :phone
    field :primary_contact_id do |_location|
      nil
    end
    include_view :address
    field :custom_fields
    fields :created_at, :updated_at
  end

  view :associated_skeleton do
    field :name
  end

  view :address do
    field :address do |location|
      {
        line1: location.address&.address1,
        city: location.address&.city,
        state: location.address&.state,
        country: location.address&.country,
        zipcode: location.address&.zip,
      }
    end
  end

  view :config_export do
    fields :name, :description, :vendor_type, :contact_name, :email, :phone, :mobile, :custom_field
    field :im_custom_field, name: :custom_field
    association :address, blueprint: AddressBlueprint, view: :config_export
  end

  view :workflow_evaluator_basic_view do
    fields :id, :name, :email
  end

  view :list do
    fields :id, :name
  end
end
