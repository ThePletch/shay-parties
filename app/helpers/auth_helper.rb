module AuthHelper
  def user_or_guest
    event = event_for_guest_cookie
    if user_signed_in?
      GuestGuidCookie.new(cookies).delete(event) if event
      return current_user
    end

    if params[:guest_guid].present?
      return Guest.find_by(guid: params[:guest_guid])
    end

    return if event.nil?

    guid = GuestGuidCookie.new(cookies).read(event)
    Guest.find_by(guid: guid) if guid.present?
  end

  private

  def event_for_guest_cookie
    if params[:event_id].present?
      Event.friendly.find(params[:event_id])
    elsif params[:poll_id].present?
      Poll.find_by(id: params[:poll_id])&.event
    elsif controller_path == "events" && action_name == "show"
      Event.friendly.find(params[:id])
    end
  rescue ActiveRecord::RecordNotFound
    nil
  end
end
