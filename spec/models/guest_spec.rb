require "rails_helper"

describe Guest do
  it "stores emails without surrounding whitespace and in lowercase" do
    guest = FactoryBot.create(:guest, email: "  Maya@Example.COM ")

    expect(guest.email).to eq "maya@example.com"
  end

  it "finds guests by email regardless of case" do
    guest = FactoryBot.create(:guest, email: "maya@example.com")

    expect(Guest.find_by(email: "MAYA@example.com")).to eq guest
  end

  it "accepts a confirmation token until the link is used" do
    guest = FactoryBot.create(:guest, confirmation_sent_at: Time.current)
    attendance = FactoryBot.create(:guest_attendance, attendee: guest)
    token = guest.confirmation_token(attendance: attendance, change: {"rsvp_status" => "No"})

    found_guest, found_attendance, change = Guest.find_by_confirmation_token(token)
    expect(found_guest).to eq guest
    expect(found_attendance).to eq attendance
    expect(change).to eq({"rsvp_status" => "No"})

    guest.update!(confirmation_sent_at: nil)
    expect(Guest.find_by_confirmation_token(token)).to be_nil
  end
end
