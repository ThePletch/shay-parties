module GuestRsvpCookieHelper
  def remember_guest(attendance)
    request.cookie_jar.signed["guest_rsvp_#{attendance.event_id}"] = JSON.generate(
      attendance_id: attendance.id,
      confirmed_at: attendance.attendee.email_confirmed_at&.to_f,
    )
  end
end

RSpec.configure do |config|
  config.include GuestRsvpCookieHelper, type: :controller
end
