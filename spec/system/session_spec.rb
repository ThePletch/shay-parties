require "rails_helper"

RSpec.describe "session", type: :system do
  it "logs out from the navbar" do
    user = FactoryBot.create(:user)
    sign_in user
    visit root_path

    click_button "Log out"

    expect(page).to have_link("Log in")
    expect(page).to have_no_button("Log out")
  end
end
