class Mobile::Cmdb::ItemsController < ApplicationController  
include  Asset::Mobile::ConfigItem
include  Asset::Mobile::CmdbHelper

before_action :require_user_login
before_action :load_item, only: [:item_properties, :item_ci_type_fields]


#New Mobile Api for Main Fields in Asset Form 
  def main_properties
    render :json => {:item_properties => main_props}
  end

  def asset_tag_search   
      unless params[:assetTag].blank? #View Asset
        @config_item = current_account.config_items.where(asset_tag: params[:assetTag]).first
        unless @config_item.blank?
          unless current_user.has_asset_permission?(@config_item) && !@config_item.trashed
            render json: { error: I18n.t('flash.general.access_denied') } and return
          end
          ci_type = @config_item.try(:ci_type)
          response = ci_type ? {:display_id => @config_item.display_id,:name => @config_item.name,
                        :ci_type_id => ci_type.id,:ci_type_name => ci_type.label,
                        :item_properties => main_props(@config_item.try(:department)),:ci_type_fields => parse_ci_type(ci_type)} : {}
          #Update Last Audit Date
          if current_user.can_manage_ci && ci_type.is_hardware? && !@config_item.try(:deleted || :disabled) #try deleted
            ci_level_0 = current_account.ci_level_0_fields.where(config_item_id: @config_item.id).first
            ci_level_0.update_columns(Cmdb::CiLevel_0Field.audit_date_field => Time.zone.now)
            response[:audit_date_updated] = 1
          else
            response[:audit_date_updated] = 0
          end
        else #Add Asset with CiType as Hardware
          hardware_ci_type = current_account.ci_types.hardware
          response = hardware_ci_type ? { :ci_type_id => hardware_ci_type.id, :ci_type_name => hardware_ci_type.label,
                                        :item_properties => main_props ,    :ci_type_fields => parse_ci_type(hardware_ci_type)} : {}
        end
        render :json => response.to_json
      else
        render :json => { :status=> "error", :message => "Asset Tag is Empty"}.to_json
      end
  end 


  def ci_types
    ci_types = []    
    current_account.ci_types.find_from_cache(:all).each { |ci_type|     
      ci_types << ci_type.as_json['ci_type']
    }
    render :json => {:ci_types => ci_types}
  end


#To get CI Fields and Field Values for Particular CI 
#used in both View Asset and Edit Asset Form
 def item_ci_type_fields 
    ci_type = @config_item.try(:ci_type)
    if ci_type
      response = {
         display_id: @config_item.display_id,
         name: @config_item.name,
         ci_type_id: ci_type.id,
         ci_type_name: ci_type.label,
         item_properties: main_props(@config_item.try(:department)),
         ci_type_fields: parse_ci_type(ci_type),
         workspace_id: @config_item&.workspace_id
        }
    else
      response = {}
    end
    render :json => response.to_json
 end

#To get CI Fields for Particular CI Type ( Eg: Laptop )
#used in Add Asset Form
 def ci_type_fields    
    ci_type = current_account.ci_types.find_from_cache({id: params[:ci_type_id]})  if params[:ci_type_id]           
    response = ci_type ? {:ci_type_fields => parse_ci_type(ci_type)} : {}    
    render :json => response.to_json
 end


private
  def parse_ci_type(ci_type)
    type_fields = get_ci_fields(ci_type)    
    addCostSection(ci_type, type_fields)    
    return type_fields
  end

  def get_ci_fields(ci_type)
    return nil unless ci_type
    field_array = ci_type.get_path_fields   
    map = field_array.map do |ci_type_hash| {
              id: ci_type_hash[:id],
              fields_header:  ci_type_hash[:ci_type_name],
              fields: get_ci_fields_hash(ci_type_hash[:ci_field])
            }      
          end
    return map
  end

  def addCostSection(ci_type, type_field_array)
   return if type_field_array.nil? || ci_type.root.ref_id != Cmdb::CmdbConstants::CI_TYPES[:hardware]
    hardware_id = current_account.ci_types.hardware.id
    costHeader = nil

    type_field_array.each do |ci_type|
      next if ci_type[:id] !=  hardware_id
       costField =  ci_type[:fields].find{|field| field[:field_type] == "default_cost"}
       costHeader = costSection
       costHeader[:fields].insert(0,costField)
       ci_type[:fields].delete(costField)
       break
    end
    type_field_array.insert(1, costHeader) if costHeader
  end

  def load_item
    @config_item =  current_account.config_items.where(display_id: params[:id]).first if params[:id]

    unless current_user.has_asset_permission?(@config_item) && !@config_item.trashed
      render :json => { :error => I18n.t(:'flash.general.access_denied') }
    end
  end
  
end
