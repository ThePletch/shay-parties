class GuestMailer < ApplicationMailer
  def confirm_rsvp(guest:, attendance:, change: nil)
    @guest = guest
    @attendance = attendance
    @event = attendance.event
    @change = change
    @confirm_url = event_guest_confirmation_url(
      @event,
      token: guest.confirmation_token(attendance: attendance, change: change),
      locale: I18n.locale,
    )

    mail(to: guest.email, subject: t(".subject", title: @event.title))
  end
end
