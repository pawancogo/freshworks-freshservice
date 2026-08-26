module SupportSortFilterUtil
  TOOLBAR_LINK_OPTIONS = {
    'data-remote' => true,
    'data-response-type' => 'script',
    'data-method' => :get,
    'data-ignore-portal' => :true
  }

  # Will set a cookie until the browser cache is cleared
  def set_cookie(type, default_value)
    cookies[type] = (params[type] ? (params[type]) : ((!cookies[type].blank?) ? (cookies[type]) : (default_value))).to_sym
  end

  def get_toolbar_link_options(item_name)
    TOOLBAR_LINK_OPTIONS.merge('data-loading-box' => "#{item_name}-list")
  end
end
