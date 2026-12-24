require "rails_helper"

RSpec.describe "event form", type: :system do
  it "fills a new event from a prior address" do
    event = FactoryBot.create(:event)
    sign_in event.owner
    visit new_event_path

    click_button "Add a location"
    select event.address.street, from: "event_address_id"

    expect(page).to have_field("event_address_attributes_street", with: event.address.street, disabled: true)
    expect(page).to have_field("event_address_attributes_street2", with: event.address.street2, disabled: true)
    expect(page).to have_field("event_address_attributes_city", with: event.address.city, disabled: true)
    expect(page).to have_field("event_address_attributes_zip_code", with: event.address.zip_code, disabled: true)
  end

  it "opens the header photo crop panel" do
    event = FactoryBot.create(:event)
    event.photo.attach(
      io: file_fixture("test_image.png").open,
      filename: "test_image.png",
      content_type: "image/png"
    )
    sign_in event.owner
    visit edit_event_path(event)

    expect(page).to have_no_css("#event-photo-crop")
    click_button "Adjust crop"
    expect(page).to have_css("#event-photo-crop")
    expect(page).to have_css("#photo-preview")
    expect(page).to have_button("Hide crop")
  end
end
