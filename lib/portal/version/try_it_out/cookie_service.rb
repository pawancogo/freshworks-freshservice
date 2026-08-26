# frozen_string_literal: true

class Portal::Version::TryItOut::CookieService
  def initialize(cookies:, portal: nil)
    @portal = portal
    @cookies = cookies
  end

  def set_cookie
    return unless @portal.try_it_out?
    @cookies['try_it_out'] = {
      value: true,
      expires: 1.year.from_now
    }
  end

  def clear_cookie
    @cookies.delete('try_it_out')
  end

  def cookie_present?
    @cookies['try_it_out'].present?
  end
end
