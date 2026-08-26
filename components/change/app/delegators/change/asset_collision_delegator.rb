# frozen_string_literal: true
module Change
  class AssetCollisionDelegator < BaseDelegator
    attr_accessor :change_id, :item_ids, :ci_name_id_mapping, :items_hash, :asset_hash

    validate :change_presence
    validate :assets_presence, if: -> { !@current_account.itam_powered_from_device42? && @item_ids.present? }
    validate :config_items_presence, if: -> { @current_account.itam_powered_from_device42? && @items_hash.present? }

    def initialize(options)
      @current_account = Account.current
      @change_display_id = options[:change_id]
      @item_ids = options[:item_ids] if options[:item_ids]
      construct_items_hash(options) # { business_services: [], assets: [], resouces: [], devices: [] }
      super
    end

    private

    def construct_items_hash(options)
      @items_hash = {}
      Itam::Constants::CONFIG_ITEM_TYPE_NAMES.each { |item_type| @items_hash[item_type] = options[item_type] if options[item_type].present? }
    end

    def change_presence
      @change_id = -1 and return unless @change_display_id
      change = @current_account.itil_changes.find_by(display_id: @change_display_id)
      errors.add(:change_id, :invalid_value) and return unless change
      @change_id = change.id
      requests = @current_account.cmdb_requests.where("requestable_type = 'Itil::Change' and requestable_id = ?", @change_id)
      populate_ci_data(requests)
    end

    def assets_presence
      @asset_hash = {}
      @current_account.config_items.where(asset_where_condition).select(:name, :id)
        .map { |asset| @asset_hash[asset.id] = asset.name }
      errors.add(:item_ids, :invalid_value) and return unless @asset_hash.any?
      # Replacing item_ids (of asset), display_ids with ids
      @item_ids = @asset_hash.keys
    end

    def config_items_presence
      cis = Itam::Services::Cmdb::ConfigItemsReader.new.list(@items_hash, [:name].concat(Itam::Constants::CONFIG_ITEM_TYPES_ID_FIELDS))
      if cis.empty? || cis['errors'].present?
        Rails.logger.info("Error while fetching D42 CIs for account #{@current_account.id}: #{cis}") if cis['errors'].present?
        errors.add(:ci_ids, :invalid_value) and return
      end
      populate_valid_ci_data(cis)
    end

    def asset_where_condition
      column_name = (@change_id == -1) ? 'display_id' : 'id'
      [" #{column_name} in (?) ", @item_ids]
    end

    def populate_ci_data(requests)
      if @current_account.itam_powered_from_device42? # selecting only the first 1000 records. Decision was made based on the current data that a change has less than 1000 CIs associated to it.
        @items_hash = requests.first(1000).group_by(&:item_type).transform_values { |request| request.map(&:item_id) }.transform_keys { |k| Itam::Cmdb::Request::ITEM_TYPE_BY_ID[k] } # { business_services: [], assets: [], resources: [], devices: [] }
      else
        @item_ids = requests.pluck(:item_id)
      end
    end

    def populate_valid_ci_data(cis)
      @ci_name_id_mapping = {}.with_indifferent_access
      if @current_account.itam_powered_from_device42?
        cis.each do |item_type, item_ids|
          next if Itam::Constants::ID_FIELDS_BY_CONFIG_ITEM_TYPES[item_type].blank?
          id_field_name = Itam::Constants::ID_FIELDS_BY_CONFIG_ITEM_TYPES[item_type]
          ci_hash = {}
          item_ids.each do |item|
            ci_hash[item[id_field_name]] = item['name']
          end
          @ci_name_id_mapping[item_type] = ci_hash
        end # {'business_services':[{'id': 1, 'name': 'Test_CI_1'}, {id: 2, 'name': 'Test_CI_2'}], 'devices':[{'id': 1, name:'Device_CI_1'}, {'id':2, name:'Device_CI_2'}]} to { business_services: { 1: 'Test_CI_1', 2: 'Test_CI_2'}, devices: { 1: 'Device_CI_1', 2: 'Device_CI_2'}}
        @items_hash = @ci_name_id_mapping.transform_values(&:keys) # { business_services: [1,2], devices: [1,2] }
      else
        cis.map { |asset| @ci_name_id_mapping[asset.id] = asset.name }
        @item_ids = @ci_name_id_mapping.keys # Replacing item_ids (of asset), display_ids with ids
      end
    end
  end
end
