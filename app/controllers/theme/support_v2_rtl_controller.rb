# frozen_string_literal: true

class Theme::SupportV2RtlController < Theme::SupportV2Controller
  THEME_URL = "#{Rails.root}/public/src/rtl/portal_v2/main.scss"

  private

  def theme_load_path
    @theme_load_path ||= "#{Rails.root}/public/src/rtl/portal_v2"
  end
end
