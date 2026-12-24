require "rails_helper"

RSpec.describe "unconfirmed email", type: :system do
  it "resends the confirmation email from the banner" do
    user = FactoryBot.create(:user, :unconfirmed)
    sign_in user
    visit root_path
    ActionMailer::Base.deliveries.clear

    click_button "Resend confirmation email"

    expect(page).to have_button("Resend confirmation email")
    expect(page).to have_text("Please confirm your email address to organize events, send invites, and post comments.")
    expect(ActionMailer::Base.deliveries.last.to).to eq [user.email]
    expect(ActionMailer::Base.deliveries.last.subject).to eq "Confirmation instructions"
  end
end
