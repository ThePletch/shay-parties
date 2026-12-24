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
end
