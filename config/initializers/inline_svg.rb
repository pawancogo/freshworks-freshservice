InlineSvg.configure do |config|
    config.asset_file = InlineSvg::CachedAssetFile.new(
      paths: [
        "#{Rails.root}/public/images/nav-icons",
        "#{Rails.root.join('public/images/workspace/icons')}"
      ],
      filters: /\.svg/
    )
end