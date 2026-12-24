module AuthHelper
  def user_or_guest
    event = event_for_guest_cookie
    if user_signed_in?
      GuestRsvpCookie.new(cookies).delete(event) if event
      return current_user
    end

    return unless event

    cookie = GuestRsvpCookie.new(cookies)
    payload = cookie.read(event)
    return unless payload

    attendance = event.attendances.includes(:attendee).find_by(id: payload[:attendance_id], attendee_type: "Guest")
    guest = attendance&.attendee
    if guest.nil? || guest.email_confirmed_at&.to_f != payload[:confirmed_at]
      cookie.delete(event)
      return
    end

    guest
  end

  private

  def event_for_guest_cookie
    case controller_path
    when "events"
      Event.friendly.find_by_friendly_id(params[:id]) if action_name.in?(%w[show ical])
    when "attendances", "comments"
      if params[:event_id].present?
        Event.friendly.find_by_friendly_id(params[:event_id])
      elsif controller_path == "attendances"
        Attendance.find_by(id: params[:id])&.event
      else
        Comment.find_by(id: params[:id])&.event
      end
    when "polls"
      Poll.find_by(id: params[:poll_id])&.event
    when "poll_responses"
      if params[:poll_id].present?
        Poll.find_by(id: params[:poll_id])&.event
      else
        PollResponse.find_by(id: params[:id])&.event
      end
    when "guest_confirmations", "guest_sessions"
      Event.friendly.find_by_friendly_id(params[:event_id])
    end
  end
end
