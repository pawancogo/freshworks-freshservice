class Itil::BannerBlueprint < ApplicationBlueprint

    view :banner do
      association :listBanners, name: :bannerList ,blueprint: BannerListBlueprint
      fields :index
    end
  end 

  