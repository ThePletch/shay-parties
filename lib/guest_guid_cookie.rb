class GuestGuidCookie
  def initialize(cookies)
    @cookies = cookies
  end

  def read(event)
    @cookies[GuestGuidCookieKey.cookie_name(event)].presence
  end

  def write(event, guid)
    @cookies[GuestGuidCookieKey.cookie_name(event)] = {
      **cookie_options,
      value: guid,
      expires: 1.year,
    }
  end

  def delete(event)
    @cookies.delete(GuestGuidCookieKey.cookie_name(event), cookie_options)
  end

  private

  def cookie_options
    {
      httponly: true,
      same_site: :lax,
      secure: Rails.application.config.assume_ssl,
    }
  end
end
