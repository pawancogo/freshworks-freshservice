# frozen_string_literal: true
class Cmdb::BarcodeController < ApplicationController
  include Asset::BarcodeUtil
  include Itil::PlaceHoldersHelper
  include Integrations::Constants
  include Cmdb::CmdbConstants

  before_action :load_required_bulk_items, :only => [:bulk_barcodes]

  def bulk_barcodes
    @barcode_responses = generate_barcodes(@items, @layoutProps)
    respond_to do |format|
      format.json { render json: { :success => true, :barcode_data=> @barcode_responses } }      
    end
  end

  private 

    def load_required_bulk_items
      load_layout_properties
      place_holders = ["asset_tag"] #by default
      # layoutProps is JSON object. so we used to check all the hirarchy data presence.
      if @layoutProps && @layoutProps[:ald_text_values].present? && @layoutProps[:ald_text_values][:text_value].present?
        asset_place_holders_to_attr_name.each do |key, value|
          place_holders << value if @layoutProps[:ald_text_values]["text_value"].include? key
        end
      end
      place_holders.uniq!
      attr_to_select = ["cmdb_config_items.*"] #by default
      join_query = "".dup # .dup because frozen string literal pragma is used.
      tables_to_include = []
      place_holders.each do |prop|
        case prop
        when "used_by"
          tables_to_include << :user
        when "managed_by"
          tables_to_include << :agent
        when "department","company"
          tables_to_include << :department
        when "location"
          tables_to_include << :location
        when "serial_number"
          join_query << " LEFT JOIN cmdb_ci_level_0_fields on cmdb_ci_level_0_fields.config_item_id = cmdb_config_items.id and cmdb_ci_level_0_fields.account_id = cmdb_config_items.account_id"
          attr_to_select << "case
                              when cmdb_config_items.roots_ref_id = #{Cmdb::CmdbConstants::CI_TYPES[:hardware]} then cmdb_ci_level_0_fields.string_ci_02
                              else NULL
                            end as #{prop}"
        when "ip_address"
          join_query << " INNER JOIN cmdb_ci_types on cmdb_ci_types.id = cmdb_config_items.ci_type_id and cmdb_ci_types.account_id = cmdb_config_items.account_id"
          join_query << " LEFT JOIN cmdb_ci_level_1_fields on cmdb_ci_level_1_fields.config_item_id = cmdb_config_items.id and cmdb_ci_level_1_fields.account_id = cmdb_config_items.account_id"
          join_query << " LEFT JOIN cmdb_ci_level_2_fields on cmdb_ci_level_2_fields.config_item_id = cmdb_config_items.id and cmdb_ci_level_2_fields.account_id = cmdb_config_items.account_id"
          attr_to_select << "case 
                              when cmdb_ci_types.ref_id between 115005000000000 and 115005999999999 then cmdb_ci_level_1_fields.string_ci_49 
                              when cmdb_ci_types.ref_id between 115045000000000 and 115045999999999 then cmdb_ci_level_1_fields.string_ci_03 
                              when cmdb_ci_types.ref_id between 115050000000000 and 115050999999999 then cmdb_ci_level_1_fields.string_ci_03
                              when cmdb_ci_types.ref_id between 115055000000000 and 115055999999999 then cmdb_ci_level_1_fields.string_ci_03
                              when cmdb_ci_types.ref_id between 115060000000000 and 115060999999999 then cmdb_ci_level_1_fields.string_ci_03
                              when cmdb_ci_types.ref_id between 115030000000000 and 115030999999999 then cmdb_ci_level_1_fields.string_ci_02
                              when cmdb_ci_types.ref_id between 115015010000000 and 115015010999999 then cmdb_ci_level_2_fields.string_ci_01
                              else NULL
                            end as #{prop}"
        end
      end
      @items = current_account.config_items.includes(tables_to_include.uniq).select(attr_to_select).joins(join_query).find_all_by_param((params[:id] || params[:ids]))
      @items = construct_items_with_req_attr(place_holders)

    end

    def load_layout_properties
      @layoutProps = nil
      ald_app = current_account.installed_app_data("asset_label_designer")
      if ald_app.present?
        @layoutProps = {}
        @layoutProps = ald_app.configs[:inputs]
        @layoutProps[:ald_text_values] = JSON.parse(@layoutProps[:ald_text_values]) if @layoutProps[:ald_text_values].present?
        if @layoutProps[:ald_qrcode_values].present?
          @layoutProps[:ald_qrcode_values] = JSON.parse(@layoutProps[:ald_qrcode_values])
        else
          @layoutProps[:ald_barcode_values] = JSON.parse(@layoutProps[:ald_barcode_values])
        end
        @layoutProps[:ald_image_values] = JSON.parse(@layoutProps[:ald_image_values]) if @layoutProps[:ald_image_values].present?
      end
    end

    def construct_items_with_req_attr place_holders
      place_holders_objs = []
      @items.each do |item| 
        place_holder_obj = {}
          place_holders.each do |place_holder|
            place_holder_obj[place_holder] = place_holder_attr(item,place_holder)
          end
        place_holders_objs << place_holder_obj
      end
      place_holders_objs
    end

    def place_holder_attr item, place_holder
      case place_holder
            when "display_name"
              item.name
            when "asset_tag"
              item.asset_tag
            when "used_by"
              item.used_by
            when "managed_by"
              item.agent_name
            when "department","company"
              item.department_name
            when "location"
              item.location_name
            when "serial_number","ip_address"
              item[place_holder]
            end
    end
end
