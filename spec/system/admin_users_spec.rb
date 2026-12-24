require "rails_helper"

RSpec.describe "admin users", type: :system do
  it "asks before suspending and unsuspending a user" do
    admin = FactoryBot.create(:user, :admin)
    target = FactoryBot.create(:user, name: "Target User")
    sign_in admin
    visit admin_user_path(target)

    dismiss_confirm { click_button "Suspend" }
    expect(target.reload).not_to be_suspended

    accept_confirm { click_button "Suspend" }
    expect(page).to have_text("User suspended.")
    expect(page).to have_button("Unsuspend")
    expect(target.reload).to be_suspended

    dismiss_confirm { click_button "Unsuspend" }
    expect(target.reload).to be_suspended

    accept_confirm { click_button "Unsuspend" }
    expect(page).to have_text("User unsuspended.")
    expect(page).to have_button("Suspend")
    expect(target.reload).not_to be_suspended
  end
end
