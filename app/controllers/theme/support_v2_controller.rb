# frozen_string_literal: true

class Theme::SupportV2Controller < Theme::SupportController
  THEME_URL = "#{Rails.root}/public/src/portal_v2/main.scss"
  THEME_ALLOWED_OPTS = Portal::Template::DEFAULT_PREFERENCES[:v2].keys

  private

  def theme_load_path
    @theme_load_path ||= "#{Rails.root}/public/src/portal_v2"
  end
end
