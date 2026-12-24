require "rails_helper"

RSpec.describe "hosted events", type: :system do
  it "asks before deleting a hosted event" do
    event = FactoryBot.create(:event, title: "Rooftop dinner", start_time: Time.current, end_time: Time.current + 1.day)
    sign_in event.owner
    visit hosted_events_path

    expect(page).to have_link("Rooftop dinner")

    dismiss_confirm { click_button "Delete" }
    expect(page).to have_link("Rooftop dinner")
    expect(Event.find_by(id: event.id)).to be_present

    accept_confirm { click_button "Delete" }
    expect(page).to have_text("Event was successfully deleted.")
    expect(page).to have_no_link("Rooftop dinner")
    expect(Event.find_by(id: event.id)).to be_nil
  end
end
