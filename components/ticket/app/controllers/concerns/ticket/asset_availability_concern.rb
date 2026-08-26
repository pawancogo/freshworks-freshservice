# frozen_string_literal: true
module Ticket::AssetAvailabilityConcern
  extend ActiveSupport::Concern
  include Itam::AssetAvailabilityParamsHelper

  included do
    before_action :validate_availability_params, :load_selected_assets, :selected_assets_available?, only: [:availability]
  end

  PERMITTED_AVAILABILITY_PARAMS = %w(from_date to_date location_id)
  RESERVED_ASSETS_CONDITION = "requestable_type = 'Catalog::RequestedItem' and item_id in (?) and item_type = ? and from_date < ? && to_date > ?"

  def availability
    @response_data = check_asset_availability
    render '/response'
  end

  private

  def validate_availability_params
    params.permit(*ApiConstants::DEFAULT_PARAMS, *PERMITTED_AVAILABILITY_PARAMS)
    @availability_validation = Ticket::AssetAvailabilityValidation.new(params, nil, true)
    render_errors(@availability_validation.errors, @availability_validation.error_options) unless @availability_validation.valid?
  end

  def selected_assets_available?
    return if @selected_assets.present?
    @response_data = { availability: false }
    render '/response'
  end

  def load_selected_assets
    return unless @item.fulfillment_option_configured?

    @selected_assets = Account.current.itam_powered_from_device42? ? fetch_itam_devices : fetch_legacy_assets
  end

  def fetch_itam_devices
    Itam::Services::Cmdb::DevicesReader.new.list(build_list_loaner_device_args(@item, params.slice(:location_id)), [:device_id])
  end

  def fetch_legacy_assets
    @item.asset_scope(
      product_id: @item.product_id,
      ci_type_id: @item.ci_type_id,
      location_id: params[:location_id],
      skip_asset_permission_check: true
    ).pluck(:config_item_id)
  end

  def check_asset_availability
    @from, @to = Time.zone.parse(params[:from_date]), Time.zone.parse(params[:to_date])
    available_assets = get_available_assets
    return { availability: true, temp_asset_id: available_assets.first } if available_assets.present?
    available_slots = get_available_slots
    available_slots.present? ? { availability: true, slots: available_slots } : { availability: false }
  end

  def get_available_assets
    reserved_assets = current_account.cmdb_requests.where([RESERVED_ASSETS_CONDITION, @selected_assets, Itam::Cmdb::Request.cmdb_request_devices_item_type, @to, @from]).uniq.pluck(:item_id)
    return (@selected_assets - reserved_assets)
  end

  def get_available_slots
    interval = @to - @from
    bubble_hash, asset_hash = {}, {}
    return [] unless process_hash_data(bubble_hash, asset_hash, interval)
    generate_available_slots(bubble_hash, asset_hash, interval)
  end

  def process_hash_data(bubble_hash, asset_hash, interval)
    end_of_day = @from + 1.day
    if end_of_day >= @to
      process_data_less_than_day(bubble_hash, asset_hash, interval, end_of_day)
    else
      # drop assets which are occupied
      drop_assets = current_account.cmdb_requests.where([RESERVED_ASSETS_CONDITION, @selected_assets, Itam::Cmdb::Request.cmdb_request_devices_item_type, @to, end_of_day]).uniq.pluck(:item_id)
      @selected_assets -= drop_assets
      return false if @selected_assets.empty?
      process_data_more_than_day(bubble_hash, asset_hash, interval, end_of_day)
    end
  end

  def process_data_less_than_day(bubble_hash, asset_hash, interval, end_of_day)
    start_date = @from
    end_date = end_of_day + interval
    reserved_assets_data = current_account.cmdb_requests.where([RESERVED_ASSETS_CONDITION, @selected_assets, Itam::Cmdb::Request.cmdb_request_devices_item_type, end_date, start_date]).select([:from_date, :to_date, :item_id]).order([:item_id, :from_date])
    grouped_data = reserved_assets_data.group_by { |i| i.item_id }
    build_hash_less_than_day(bubble_hash, asset_hash, interval, grouped_data, end_date)
  end

  def build_hash_less_than_day(bubble_hash, asset_hash, interval, grouped_data, end_date)
    grouped_data.each do |asset_id, request_array|
      start = request_array.shift.to_date
      request_array.each do |req|
        if hash_condition(start, req.from_date, interval, bubble_hash[start])
          bubble_hash[start] = req.from_date
          asset_hash[start] = asset_id
        end
        start = req.to_date
      end
      next unless end_date > start && hash_condition(start, end_date, interval, bubble_hash[start])
      bubble_hash[start] = end_date
      asset_hash[start] = asset_id
    end
  end

  def process_data_more_than_day(bubble_hash, asset_hash, interval, end_of_day)
    asset_data = current_account.cmdb_requests.where(["cmdb_requests.requestable_type = 'Catalog::RequestedItem' && cmdb_requests.item_id in (?) and (cmdb_requests.to_date >= ? and cmdb_requests.to_date <= ?) ||  (cmdb_requests.from_date >= ? && cmdb_requests.from_date <= ?)", @selected_assets, @from, end_of_day, @to, @to + (1.day)]).select([:from_date, :to_date, :item_id]).order([:item_id, :from_date])
    grouped_data = asset_data.group_by { |a| a.item_id }
    build_hash_more_than_day(bubble_hash, asset_hash, interval, grouped_data, end_of_day)
  end

  def build_hash_more_than_day(bubble_hash, asset_hash, interval, grouped_data, end_of_day)
    grouped_data.each do |asset_id, request_array|
      bubble_start = nil
      bubble_end = nil
      request_array.each do |req|
        bubble_start = req.to_date if req.to_date <= end_of_day
        if req.from_date >= @to
          bubble_end = req.from_date
          break
        end
      end
      bubble_end = (@to + 1.day) unless bubble_end
      next unless bubble_start && hash_condition(bubble_start, bubble_end, interval, bubble_hash[bubble_start])
      bubble_hash[bubble_start] = bubble_end
      asset_hash[bubble_start] = asset_id
    end
  end

  def hash_condition(start, bubble_end, interval, bubble_start)
    (bubble_end - start) >= interval && ((bubble_start && bubble_start < bubble_end) || bubble_start.nil?)
  end

  def generate_available_slots(bubble_hash, asset_hash, interval, avail_slots = [])
    bubble_array = bubble_hash.sort
    prev_to_date = nil
    bubble_array.each do |req|
      from_date = req[0]
      to_date = req[0] + interval
      if prev_to_date
        next if prev_to_date >= req[1]
        if req[0] < prev_to_date
          next unless req[1] - prev_to_date >= interval
          from_date = prev_to_date
          to_date = from_date + interval
        end
      end
      loop do
        avail_slots << {
          from_date: [formated_date(from_date, format: :short_day_with_month_and_time), from_date],
          to_date: [formated_date(to_date, format: :short_day_with_month_and_time), to_date],
          temp_asset_id: asset_hash[req[0]]
        }
        from_date += Catalog::ItemConstants::MINIMUM_TIME_INTERVAL
        to_date = from_date + interval
        break if to_date > req[1]
      end
      prev_to_date = req[1]
    end
    return {} if avail_slots.empty?
    avail_slots
  end
end
