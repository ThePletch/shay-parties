module GuestGuidCookieKey
  module_function

  def cookie_name(event)
    "guest_guid_#{event.id}"
  end
end
