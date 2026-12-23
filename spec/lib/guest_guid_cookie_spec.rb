require "rails_helper"

class GuestGuidCookieJar
  def initialize
    @values = {}
    @options = {}
  end

  def [](key)
    @values[key]
  end

  def []=(key, options)
    @values[key] = options[:value]
    @options[key] = options
  end

  def delete(key, options = {})
    @options[key] = options
    @values.delete(key)
  end

  def options_for(key)
    @options[key]
  end
end

RSpec.describe GuestGuidCookie do
  let(:event) { instance_double(Event, id: 4) }
  let(:other_event) { instance_double(Event, id: 9) }
  let(:cookies) { GuestGuidCookieJar.new }
  let(:guest_guid_cookie) { described_class.new(cookies) }

  it "names the cookie for the event" do
    expect(GuestGuidCookieKey.cookie_name(event)).to eq "guest_guid_4"
  end

  it "stores a guid in a cookie named for that event" do
    guest_guid_cookie.write(event, "new-guid")

    expect(guest_guid_cookie.read(event)).to eq "new-guid"
    expect(guest_guid_cookie.read(other_event)).to be_nil
    expect(cookies.options_for("guest_guid_4")).to include(
      httponly: true,
      same_site: :lax,
      secure: false,
      expires: 1.year,
    )
  end

  it "marks the cookie secure when the app assumes ssl" do
    original = Rails.application.config.assume_ssl
    Rails.application.config.assume_ssl = true

    guest_guid_cookie.write(event, "new-guid")

    expect(cookies.options_for("guest_guid_4")[:secure]).to be true
  ensure
    Rails.application.config.assume_ssl = original
  end

  it "overwrites the guid already stored for that event" do
    guest_guid_cookie.write(event, "previous-guid")
    guest_guid_cookie.write(event, "new-guid")

    expect(guest_guid_cookie.read(event)).to eq "new-guid"
  end

  it "removes the guid stored for that event" do
    guest_guid_cookie.write(event, "stored-guid")
    guest_guid_cookie.write(other_event, "other-guid")

    guest_guid_cookie.delete(event)

    expect(guest_guid_cookie.read(event)).to be_nil
    expect(guest_guid_cookie.read(other_event)).to eq "other-guid"
    expect(cookies.options_for("guest_guid_4")).to include(
      httponly: true,
      same_site: :lax,
      secure: false,
    )
  end

  it "deletes a secure cookie with the secure flag" do
    original = Rails.application.config.assume_ssl
    Rails.application.config.assume_ssl = true
    guest_guid_cookie.write(event, "stored-guid")

    guest_guid_cookie.delete(event)

    expect(cookies.options_for("guest_guid_4")).to include(secure: true)
  ensure
    Rails.application.config.assume_ssl = original
  end
end
