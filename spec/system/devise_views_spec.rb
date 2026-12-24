require "rails_helper"

RSpec.describe "Devise views", type: :system do
  it "logs in from the standardized sign-in page" do
    user = FactoryBot.create(:user, email: "host@example.com", password: "wordpass", password_confirmation: "wordpass")

    visit new_user_session_path
    expect(page).to have_css("h1.title", text: "Log in")
    expect(page).to have_link("...or sign up")
    expect(page).to have_link("Forgot your password?")

    fill_in "Email", with: user.email
    fill_in "Password", with: "wordpass"
    click_button "Log in"

    expect(page).to have_button("Log out")
    expect(page).to have_text("Signed in successfully.")
  end

  it "signs up from the standardized registration page" do
    visit new_user_registration_path
    expect(page).to have_css("h1.title", text: "Sign up")
    expect(page).to have_link("...or log in")

    fill_in "Email", with: "new-host@example.com"
    fill_in "Name", with: "New Host"
    fill_in "Password", with: "wordpass"
    fill_in "Confirm password", with: "wordpass"
    click_button "Sign up"

    expect(User.find_by(email: "new-host@example.com")).to be_present
  end

  it "requests password reset instructions" do
    user = FactoryBot.create(:user)

    visit new_user_password_path
    expect(page).to have_css("h1.title", text: "Forgot your password?")
    fill_in "Email", with: user.email
    click_button "Send me reset password instructions"

    expect(page).to have_text("You will receive an email with instructions on how to reset your password in a few minutes.")
  end

  it "updates the signed-in profile page" do
    user = FactoryBot.create(:user, name: "Pat Host")
    sign_in user

    visit edit_user_registration_path
    expect(page).to have_css("h1.title", text: "Edit Pat Host")
    fill_in "Name", with: "Pat Updated"
    fill_in "Current password", with: "wordpass"
    click_button "Update"

    expect(page).to have_text("Your account has been updated successfully.")
    expect(user.reload.name).to eq("Pat Updated")
  end

  it "shows translated sign-in copy in Spanish" do
    visit new_user_session_path(locale: :es)

    expect(page).to have_css("h1.title", text: "Iniciar")
    expect(page).to have_button("Iniciar")
    expect(page).to have_link("...o registrar")
    expect(page).to have_link("¿Olvidó su contraseña?")
    expect(page).to have_no_text("translation missing")
  end
end
