class GuestRsvpCookie
  LIFETIME = 1.year

  def initialize(cookies)
    @cookies = cookies
  end

  def read(event)
    payload = @cookies.signed[cookie_name(event)]
    payload = JSON.parse(payload) if payload.is_a?(String)
    payload.is_a?(Hash) ? payload.with_indifferent_access : nil
  rescue JSON::ParserError
    nil
  end

  def write(event, attendance)
    @cookies.signed[cookie_name(event)] = {
      **cookie_options,
      value: JSON.generate(
        attendance_id: attendance.id,
        confirmed_at: attendance.attendee.email_confirmed_at&.to_f,
      ),
      expires: LIFETIME.from_now,
    }
  end

  def delete(event)
    @cookies.delete(cookie_name(event), cookie_options)
  end

  private

  def cookie_name(event)
    "guest_rsvp_#{event.id}"
  end

  def cookie_options
    {
      httponly: true,
      same_site: :lax,
      secure: Rails.application.config.assume_ssl,
    }
  end
end
