require "rails_helper"

RSpec.describe GuestMailer, type: :mailer do
  it "includes a confirmation link for the guest RSVP" do
    event = FactoryBot.create(:event, title: "Dance Party")
    guest = FactoryBot.create(:guest, name: "Maya Chen", email: "maya@example.com", confirmation_sent_at: Time.current)
    attendance = FactoryBot.create(:guest_attendance, event: event, attendee: guest)

    mail = described_class.confirm_rsvp(guest: guest, attendance: attendance, change: {"rsvp_status" => "Yes"})

    expect(mail.to).to eq ["maya@example.com"]
    expect(mail.subject).to include("Dance Party")
    body = mail.body.encoded
    expect(body).to include("Maya Chen")
    expect(body).to include("Dance Party")
    expect(body).to include("guest_confirmation")
    expect(body).to include("Yes")
  end
end
