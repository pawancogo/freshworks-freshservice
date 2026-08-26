# frozen_string_literal: true
module Asset
  module CiTypeToAssetType
    #is_assests_enabled? and ci_type_to_asset_type are defined as both class and instance methods.
    #Reason for adding class method : When a call is made to the instance method(is_assets_enabled?) from class method of some other module or class, the instance variable @assets_enabled behaves like a class variable since it uses the value(@assets_enabled) from previous requests.  
    def is_assets_enabled?
      defined?(@assets_enabled) ? @assets_enabled : @assets_enabled = Asset::CiTypeToAssetType.is_assets_enabled?
    end

    def ci_type_to_asset_type(source)
      is_assets_enabled? ? source.concat('_assets') : source
    end

    def self.is_assets_enabled?
      true
    end

    def self.ci_type_to_asset_type(source)
      is_assets_enabled? ? "#{source}_assets" : source
    end
  end
end
