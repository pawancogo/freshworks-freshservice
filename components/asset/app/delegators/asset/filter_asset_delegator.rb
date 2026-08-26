# frozen_string_literal: true
module Asset
  class FilterAssetDelegator < BaseDelegator
    attr_accessor :asset_type_id, :asset_state, :location_id

    validate :asset_state_exists?, if: -> { defined?(@asset_state) && errors[:asset_state].blank? }
    validate :location_exists?, if: -> { location_id.present? && errors[:location_id].blank? }
    validate :asset_type_exists?, if: -> { defined?(@asset_type_id) && errors[:asset_type_id].blank? }

    def initialize(params)
      @current_account = Account.current
      sanitize_and_set_instance(params)
      super(params)
    end

    private

    def sanitize_and_set_instance(params)
      %i(asset_state location_id asset_type_id).each do |key|
        next unless params.key?(key)
        params[key] = RailsFullSanitizer.sanitize(params[key])
        params[key] = nil if params[key].eql?('null') # to support null value for location_id
        instance_variable_set("@#{key}", params[key])
      end
    end

    def asset_state_exists?
      errors.add(:asset_state, :invalid_asset_state, asset_state: asset_state) if Account.current.cached_asset_states[asset_state].blank?
    end

    def location_exists?
      errors.add(:location_id, :location, location: location_id) if Account.current.cmdb_locations.find_by(id: location_id).blank?
    end

    def asset_type_exists?
      errors.add(:asset_type_id, :invalid_or_disabled_asset_type) if Cmdb::CiType.find_from_cache({ id: asset_type_id }, true).blank?
    end
  end
end
