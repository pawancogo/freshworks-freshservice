class AssetHelper

	def self.cdn_url(asset, options = {})
		ActionController::Base.helpers.asset_path(asset, options)
	end

  def self.get_presigned_asset_file_name(file_name)
    return file_name if Rails.env.development?
    @manifest ||= Rails.application.assets_manifest
    @manifest.assets[file_name]
  end
end