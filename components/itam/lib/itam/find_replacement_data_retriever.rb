# frozen_string_literal: true
module Itam
  # Orchestrates fetching replacement-capable devices from Device42, filtering reserved ones,
  #
  # @example
  #   retriever = Itam::FindReplacementDataRetriever.new(catalog_item, requested_item)
  #   devices = retriever.call # returns the devices array with the enriched fields
  #   retriever.device_ids # => [101, 102]
  class FindReplacementDataRetriever
    include Itam::AssetAvailabilityParamsHelper

    DEFAULT_FIELDS = [:device_id, :name].freeze

    attr_reader :catalog_item, :options, :arguments, :devices, :device_ids, :meta

    # @param catalog_item [Catalog::Item] The catalog item (e.g. loaner) to find replacement devices for.
    # @param requested_item [Catalog::RequestedItem] Supplies location_id, from_date, to_date for filtering.
    # @param devices_reader [Object] Responds to #list(args, columns). Default: DevicesReader.new (injected for tests).
    def initialize(params, catalog_item, requested_item, devices_reader: nil)
      @catalog_item = catalog_item
      extract_options(params, requested_item)
      @devices_reader = devices_reader || default_devices_reader
      @devices = []
      @device_ids = []
      @meta = {}
    end

    # Fetches devices from Device42, filters reserved, enriches with associations.
    # @return [Array<Hash>] Available devices with enriched fields.
    def call
      fetch_devices
      return @devices if @devices.blank?

      filter_reserved_devices!
      enrich_devices!
      @devices
    end

    private

    def extract_options(params, requested_item)
      @options = {}.with_indifferent_access.tap do |opts|
        opts[:page] = params[:page] if params[:page].present?
        opts[:per_page] = params[:per_page] if params[:per_page].present?
      end

      @arguments = {}.with_indifferent_access.tap do |args|
        # for checking reserved devices
        args[:from_date] = requested_item.from_date if requested_item.from_date.present?
        args[:to_date] = requested_item.to_date if requested_item.to_date.present?
        args.merge!(build_device42_filters(params, requested_item))
      end
    end

    def build_device42_filters(params, requested_item)
      {}.tap do |filters|
        # for applying filters in device42 api
        filters[:id] = {op: 'not_in', value: requested_item.cmdb_requests.pluck(:item_id)} if requested_item.cmdb_requests.present?
        filters[:name] = {op: 'contains', value: params[:search_term]} if params[:search_term].present?
        filters[:location_id] = requested_item.location_id if requested_item.location_id.present?
      end
    end

    def default_devices_reader
      Itam::Services::Cmdb::DevicesReader.new
    end

    def fetch_devices
      args = build_list_loaner_device_args(catalog_item, arguments)
      fields = DEFAULT_FIELDS + Itam::FindReplacement::DeviceAssociationEnricher::DEFAULT_CONFIG.keys
      @devices_reader.list(args, fields, options)
      @devices = @devices_reader.devices
      @device_ids = @devices.pluck(:device_id).compact
      @meta = @devices_reader.meta
    end

    def filter_reserved_devices!
      reserved_device_ids = Account.current.cmdb_requests.where(Itam::Cmdb::Request::RESERVED_DEVICES_WHERE_CONDITION, @device_ids, arguments[:to_date], arguments[:from_date]).uniq.pluck(:item_id)
      @devices.reject! { |d| reserved_device_ids.include?(d['device_id']) }
      @device_ids = @devices.pluck(:device_id).compact
    end

    def enrich_devices!
      Itam::FindReplacement::DeviceAssociationEnricher.call(@devices, account: Account.current)
    end
  end
end
