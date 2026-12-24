class GuestSessionsController < ApplicationController
  before_action :set_event

  def new
  end

  def create
    unless Cloudflare::Turnstile.verify(params["cf-turnstile-response"], remote_ip: request.remote_ip)
      flash.now[:alert] = t("turnstile.failed")
      render :new, status: :unprocessable_content
      return
    end

    email = Guest.normalize_value_for(:email, params[:email].to_s)
    attendance = GuestAttendanceLookup.individual_rsvp(event: @event, email: email) ||
      GuestAttendanceLookup.plus_ones(event: @event, email: email).first

    if attendance && !attendance.attendee.confirmation_recently_sent?
      attendance.attendee.update!(confirmation_sent_at: Time.current)
      GuestMailer.confirm_rsvp(guest: attendance.attendee, attendance: attendance).deliver_now
    end

    redirect_to event_path(@event), notice: t("guest.session.link_sent")
  end

  def destroy
    GuestRsvpCookie.new(cookies).delete(@event)
    redirect_to event_path(@event)
  end

  private

  def set_event
    @event = Event.friendly.find_by_friendly_id(params[:event_id])
  end
end
