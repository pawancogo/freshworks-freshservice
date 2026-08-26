# frozen_string_literal: true

module Itam
  class ServiceRequestFulfillmentsController < Itam::ApplicationController
    include ApplicationHelper

    skip_before_action :load_object, :build_object
    before_action :validate_itam_powered_from_device42
    before_action :preprocess_params, :validate_params, :delegator_validation, :load_catalog_requested_item, only: [:fulfill_device, :fulfill_software]
    before_action :load_devices, :permissible_devices_available?, only: [:fulfill_device]
    before_action :check_software_fulfillment, :load_software, :load_requester, only: [:fulfill_software]

    def fulfill_device
      fulfillment_result = Itam::Ticket::Fulfillment::DevicesService.new(fulfillment_params).execute

      @response_data = fulfillment_result.response_data
      render '/response', status: fulfillment_result.response_status
    end

    def fulfill_software
      fulfillment_result = Itam::Ticket::Fulfillment::SoftwareService.new(fulfillment_params).execute

      @response_data = fulfillment_result.response_data
      render '/response', status: fulfillment_result.response_status
    end

    private

    def validate_itam_powered_from_device42
      access_denied unless current_account.itam_powered_from_device42?
    end

    def feature_name
      FeatureConstants::FULFILL_ITAM_ASSETS
    end

    def allowed_to_access?
      api_current_user.can_fulfill_service_request?
    end

    def allowed_permit_action?
      [:fulfill_device, :fulfill_software].include?(action)
    end

    def accessible_permit_keys
      if action.eql?(:fulfill_device)
        [*Itam::Constants::BASE_FIELDS_FULFILL_DEVICE, {'requested_item' => Itam::Constants::REQUESTED_ITEM_FIELDS_FULFILL}, {'device' => Itam::Constants::DEVICE_FIELDS_FULFILL_DEVICE}]
      elsif action.eql?(:fulfill_software)
        [*Itam::Constants::BASE_FIELDS_FULFILL_SOFTWARE, {'requested_item' => Itam::Constants::REQUESTED_ITEM_FIELDS_FULFILL}]
      end
    end

    def preprocess_params
      params[cname][:device_ids] = params[cname][:device_ids].split(',').map(&:strip).map(&:to_i) if params[cname][:device_ids].present?
    end

    def validate_params
      validator = ::Itam::ServiceRequestFulfillmentsValidationFactory.create(params)
      render_custom_errors(validator, true) unless validator.valid?
    end

    def delegator_validation
      @delegator = ::Itam::ServiceRequestFulfillmentsDelegator.new(params[cname][:requested_item_id])
      render_custom_errors(@delegator, true) unless @delegator.valid?
    end

    def load_catalog_requested_item
      @catalog_requested_item = @delegator.catalog_requested_item
    end

    def fulfillment_params
      base_fulfillment_params.merge(action_specific_params)
    end

    def base_fulfillment_params
      { catalog_requested_item: @catalog_requested_item, stage: requested_item_params[:stage] }
    end

    def action_specific_params
      action.eql?(:fulfill_device) ? device_fulfillment_params : software_fulfillment_params
    end

    def device_fulfillment_params
      device_params = params[cname][:device]
      { devices: @devices, state: device_params[:state], department_id: device_params[:department_id], user_id: device_params[:user_id] }
    end

    def software_fulfillment_params
      { software: @software, user_id: @requested_for_user.id }
    end

    def requested_item_params
      params[cname][:requested_item]
    end

    def load_devices
      @devices = Itam::Cache::Device.filter_and_pluck(filters: { id: params[cname][:device_ids] })
    end

    def permissible_devices_available?
      access_denied if @devices.empty?
    end

    def check_software_fulfillment
      @catalog_requested_item&.software?
    end

    def load_software
      @software = Itam::Services::Cmdb::SoftwareComponentsReader.new.find(params[cname][:software_id])['software']
      access_denied if @software.blank?
    end

    def load_requester
      @requested_for_user = @catalog_requested_item.service_request.requested_for_user
    end
  end
end
