class GuestConfirmationsController < ApplicationController
  before_action :set_event
  before_action :set_confirmation

  def show
  end

  def update
    guest, attendance, change = @confirmation

    Attendance.transaction do
      @event.lock!
      attendance.reload
      attendance.parent_attendance = nil
      attendance.assign_attributes(change.slice("rsvp_status", "plus_ones_attributes")) if change
      guest.name = change["name"] if change&.dig("name").present?
      guest.email_confirmed_at = Time.current
      guest.confirmation_sent_at = nil
      guest.save!
      attendance.save!
    end

    GuestRsvpCookie.new(cookies).write(@event, attendance.reload)
    redirect_to event_path(@event), notice: t("guest.confirmation.confirmed")
  rescue ActiveRecord::RecordInvalid
    redirect_to event_path(@event), alert: t("guest.confirmation.failed")
  end

  private

  def set_event
    @event = Event.friendly.find_by_friendly_id(params[:event_id])
  end

  def set_confirmation
    @confirmation = Guest.find_by_confirmation_token(params[:token])
    return redirect_to event_path(@event), alert: t("guest.confirmation.invalid") unless @confirmation

    _guest, attendance, @change = @confirmation
    return if attendance.event_id == @event.id

    redirect_to event_path(@event), alert: t("guest.confirmation.invalid")
  end
end
