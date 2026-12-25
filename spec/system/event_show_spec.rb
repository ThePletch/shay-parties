require "rails_helper"

RSpec.describe "event show", type: :system do
  it "shows the COVID test rule smaller than the rest of the page" do
    event = FactoryBot.create(:event, requires_testing: true)
    visit event_path(event)

    sizes = page.evaluate_script(<<~JS)
      (() => {
        const detail = getComputedStyle(document.querySelector(".testing-requirement small"));
        const body = getComputedStyle(document.body);
        return { detail: parseFloat(detail.fontSize), body: parseFloat(body.fontSize) };
      })()
    JS

    expect(page).to have_css("small", text: "negative rapid COVID test")
    expect(sizes["detail"]).to be < sizes["body"]
  end

  it "shows saved plus-ones as names and emails until they are edited" do
    event = FactoryBot.create(:event)
    attendance = FactoryBot.create(:attendance, event: event, attendee: event.owner, rsvp_status: "Yes")
    FactoryBot.create(
      :guest_attendance,
      event: event,
      parent_attendance: attendance,
      attendee: FactoryBot.create(:guest, name: "Sam", email: "sam@example.com")
    )
    sign_in event.owner
    visit event_path(event)

    within(".rsvp-plus-ones") do
      expect(page).to have_text("Plus-ones")
      expect(page).to have_text("+1 · Sam · sam@example.com")
      expect(page).to have_no_field("Name")
      click_button "Edit +1s"
      expect(page).to have_field("Name", with: "Sam")
      expect(page).to have_field("Email", with: "sam@example.com")
      expect(page).to have_button("Bring someone")
      expect(page).to have_button("Remove")
      expect(page).to have_button("Update")
      expect(page).to have_button("Cancel")
    end
  end

  it "keeps an existing plus-one editable after the event stops allowing them" do
    event = FactoryBot.create(:event)
    attendance = FactoryBot.create(:attendance, event: event, attendee: event.owner, rsvp_status: "Yes")
    FactoryBot.create(
      :guest_attendance,
      event: event,
      parent_attendance: attendance,
      attendee: FactoryBot.create(:guest, name: "Sam", email: "sam@example.com")
    )
    event.update!(plus_one_max: 0)
    sign_in event.owner
    visit event_path(event)

    within(".rsvp-plus-ones") do
      expect(page).to have_text("Plus-ones")
      expect(page).to have_text("+1 · Sam · sam@example.com")
      expect(page).to have_no_button("Bring someone")
      click_button "Edit +1s"
      expect(page).to have_field("Name", with: "Sam")
      expect(page).to have_field("Email", with: "sam@example.com")
    end

    find("label.btn", text: "Maybe").click

    expect(page).to have_text("RSVP updated.")
    expect(attendance.reload.rsvp_status).to eq "Maybe"
  end

  it "adds a plus-one with the same name and email fields as a guest RSVP" do
    event = FactoryBot.create(:event)
    sign_in event.owner
    visit event_path(event)
    find("label.btn", text: "Going").click

    expect(page).to have_button("Bring someone")
    click_button "Bring someone"

    within(".rsvp-plus-one") do
      expect(page).to have_field("Name")
      expect(page).to have_field("Email")
      expect(page).to have_button("Remove")
      expect(page).to have_no_css(".input-group")
    end
    expect(page).to have_button("Update")
    expect(page).to have_button("Cancel")
  end

  it "keeps update available after removing a plus-one and cancels back to the summary" do
    event = FactoryBot.create(:event, plus_one_max: 1)
    attendance = FactoryBot.create(:attendance, event: event, attendee: event.owner, rsvp_status: "Yes")
    plus_one = FactoryBot.create(
      :guest_attendance,
      event: event,
      parent_attendance: attendance,
      attendee: FactoryBot.create(:guest, name: "Sam", email: "sam@example.com")
    )
    sign_in event.owner
    visit event_path(event)

    within(".rsvp-plus-ones") do
      click_button "Edit +1s"
      expect(page).to have_no_button("Bring someone")
      click_button "Remove"
      expect(page).to have_button("Update")
      expect(page).to have_button("Bring someone")
      click_button "Cancel"
      expect(page).to have_text("+1 · Sam · sam@example.com")
      expect(page).to have_no_field("Name")
      expect(page).to have_no_button("Update")
    end

    expect(Attendance.find_by(id: plus_one.id)).to be_present
  end

  it "moves a guest RSVP, with its comments and poll answers, to a confirmed account with the same email" do
    event = FactoryBot.create(:event)
    poll = FactoryBot.create(:poll, event: event, question: "What should we eat?")
    pizza = FactoryBot.create(:poll_option, poll: poll, choice: "Pizza")
    user = FactoryBot.create(:user, name: "Maya Chen", email: "maya@example.com")

    visit event_path(event)
    find("label.btn", text: "Going").click
    fill_in "Name", with: "Maya Chen"
    fill_in "Email", with: "Maya@Example.com"
    click_button "RSVP going"
    expect(page).to have_text("Maya Chen · maya@example.com")

    find(".comment-button", text: "Write a comment").click
    within(".comment-form[data-id='new']") do
      find("textarea").set("See you there")
      click_button "Submit"
    end
    expect(page).to have_css(".comment .author", text: "Maya Chen")
    expect(page).to have_text("See you there")

    find("summary", text: "What should we eat?").click
    find("label.poll-option-choice", text: "Pizza").click
    click_button "Answer"
    expect(page).to have_content("Responded to poll.")

    guest = Guest.find_by!(email: "maya@example.com")
    attendance = guest.attendances.find_by!(event: event)
    comment = Comment.find_by!(event: event, body: "See you there")
    poll_response = poll.responses.find_by!(respondent: guest)
    expect(comment.creator).to eq guest
    expect(poll_response.poll_option).to eq pizza

    visit new_user_session_path
    fill_in "Email", with: "maya@example.com"
    fill_in "Password", with: "wordpass"
    click_button "Log in"

    visit event_path(event)
    expect(page).to have_no_css(".rsvp-identity-summary", text: "Maya Chen")
    find("label.btn", text: "Maybe").click

    expect(page).to have_text("RSVP successful.")
    expect(page).to have_css(".other-rsvps", text: "1 maybe · 0 can’t come")
    find(".other-rsvps summary").click
    expect(page).to have_css(".attendee-name", text: "You")
    expect(page).to have_no_css(".rsvp-identity-summary")
    expect(attendance.reload.attendee).to eq user
    expect(attendance.rsvp_status).to eq "Maybe"
    expect(attendance.plus_one?).to eq false
    expect(comment.reload.creator).to eq user
    expect(poll_response.reload.respondent).to eq user
    expect(Guest.find_by(id: guest.id)).to be_nil
    expect(event.attendances.count).to eq 1

    find("summary", text: "What should we eat?").click
    within("label.poll-option-choice", text: "Pizza") do
      expect(page).to have_checked_field(type: "radio", with: pizza.id)
    end
  end

  it "graduates a plus-one to an individual RSVP when a confirmed account with the same email RSVPs" do
    event = FactoryBot.create(:event)
    host_attendance = FactoryBot.create(:attendance, event: event, attendee: event.owner, rsvp_status: "Yes")
    guest = FactoryBot.create(:guest, name: "Maya", email: "maya@example.com")
    plus_one = FactoryBot.create(
      :guest_attendance,
      event: event,
      parent_attendance: host_attendance,
      attendee: guest,
      rsvp_status: "Yes",
    )
    user = FactoryBot.create(:user, name: "Maya Chen", email: "maya@example.com")

    visit event_path(event)
    expect(page).to have_css(".attendee-plus-one", text: "Maya")
    expect(page).to have_css(".with-attendee", text: "with #{event.owner.name}")

    visit new_user_session_path
    fill_in "Email", with: "maya@example.com"
    fill_in "Password", with: "wordpass"
    click_button "Log in"

    visit event_path(event)
    find("label.btn", text: "Going").click

    expect(page).to have_text("RSVP successful.")
    expect(page).to have_css(".attendee-name", text: "You")
    expect(page).to have_no_css(".attendee-plus-one")
    expect(page).to have_no_css(".with-attendee")
    expect(plus_one.reload.attendee).to eq user
    expect(plus_one.parent_attendance).to be_nil
    expect(plus_one.rsvp_status).to eq "Yes"
    expect(host_attendance.reload.plus_ones).to be_empty
    expect(Guest.find_by(id: guest.id)).to be_nil
    expect(event.attendances.count).to eq 2
  end

  it "lets a guest RSVP, come back on the same browser, and change the RSVP" do
    event = FactoryBot.create(:event)
    other_event = FactoryBot.create(:event)
    visit event_path(event)

    find("label.btn", text: "Going").click
    fill_in "Name", with: "Maya Chen"
    fill_in "Email", with: "maya@example.com"
    click_button "RSVP going"

    expect(page).to have_text("You're RSVPed as maya@example.com")
    expect(page).to have_text("Maya Chen · maya@example.com")
    expect(page).to have_current_path(event_path(event))

    visit event_path(event)
    find("label.btn", text: "Maybe").click
    expect(page).to have_text("RSVP updated.")
    expect(Guest.find_by!(email: "maya@example.com").attendances.find_by!(event: event).rsvp_status).to eq "Maybe"

    visit event_path(other_event)
    expect(page).to have_no_css(".rsvp-identity-summary", text: "Maya Chen")
  end

  it "lets someone who is not the remembered guest start over from the identity summary or its edit fields" do
    event = FactoryBot.create(:event)

    ["maya@example.com", "sam@example.com"].each do |email|
      visit event_path(event)
      find("label.btn", text: "Going").click
      fill_in "Name", with: "Maya Chen"
      fill_in "Email", with: email
      click_button "RSVP going"
      expect(page).to have_css(".rsvp-identity-summary", text: "Maya Chen · #{email}")

      if email == "sam@example.com"
        within(".rsvp-identity-summary") { click_button "Edit" }
        expect(page).to have_no_css(".rsvp-identity-summary")
      end
      click_button "Not you?"

      expect(page).to have_no_button("Not you?")
      expect(page).to have_no_text(email)
      expect(event.attendances.where(rsvp_status: "Yes").map { |attendance| attendance.attendee.email }).to include(email)
    end
  end

  it "emails a confirmation link when a guest RSVPs again with the same email" do
    event = FactoryBot.create(:event, title: "Rooftop potluck")
    guest = FactoryBot.create(:guest, name: "Maya Chen", email: "maya@example.com")
    attendance = FactoryBot.create(:guest_attendance, event: event, attendee: guest, rsvp_status: "Maybe")
    visit event_path(event)

    find("label.btn", text: "Going").click
    fill_in "Name", with: "Maya Chen"
    fill_in "Email", with: "maya@example.com"
    click_button "RSVP going"

    expect(page).to have_text("Check maya@example.com for a link")
    expect(attendance.reload.rsvp_status).to eq "Maybe"

    mail = ActionMailer::Base.deliveries.last
    link = mail.body.encoded[/http[^"\s]+guest_confirmation[^"\s]*/]
    visit URI.parse(link).request_uri
    expect(page).to have_text("Confirm your RSVP")
    expect(attendance.reload.rsvp_status).to eq "Maybe"

    click_button "Confirm"
    expect(page).to have_text("Email confirmed")
    expect(attendance.reload.rsvp_status).to eq "Yes"
    expect(page).to have_text("Maya Chen · maya@example.com")
  end

  it "lets a plus-one confirm their email and become an individual RSVP" do
    event = FactoryBot.create(:event)
    host_attendance = FactoryBot.create(:attendance, event: event, attendee: event.owner, rsvp_status: "Yes")
    guest = FactoryBot.create(:guest, name: "Maya", email: "maya@example.com")
    plus_one = FactoryBot.create(
      :guest_attendance,
      event: event,
      parent_attendance: host_attendance,
      attendee: guest,
      rsvp_status: "Yes",
    )
    visit event_path(event)

    find("label.btn", text: "Going").click
    fill_in "Name", with: "Maya Chen"
    fill_in "Email", with: "maya@example.com"
    click_button "RSVP going"

    expect(page).to have_text("Check maya@example.com for a link")
    expect(plus_one.reload.parent_attendance).to eq host_attendance

    link = ActionMailer::Base.deliveries.last.body.encoded[/http[^"\s]+guest_confirmation[^"\s]*/]
    visit URI.parse(link).request_uri
    expect(page).to have_text("listed as #{event.owner.name}'s +1")
    click_button "Confirm"

    expect(page).to have_text("Email confirmed")
    expect(plus_one.reload.parent_attendance).to be_nil
    expect(plus_one.attendee.name).to eq "Maya Chen"
    expect(plus_one.rsvp_status).to eq "Yes"
    expect(host_attendance.reload.plus_ones).to be_empty
    expect(page).to have_text("Maya Chen · maya@example.com")
    expect(page).to have_no_css(".attendee-plus-one")
  end

  it "asks a guest for a name and email only after they choose a response" do
    event = FactoryBot.create(:event, title: "Rooftop potluck")
    visit event_path(event)

    expect(page).to have_css("h1", text: "Rooftop potluck")
    expect(page).to have_no_field("Name")

    find("label.btn", text: "Going").click
    fill_in "Name", with: "Maya Chen"
    fill_in "Email", with: "maya@example.com"
    click_button "RSVP going"

    expect(page).to have_text("Maya Chen · maya@example.com")
    expect(page).to have_css(".attendee-name", text: "Maya Chen")
    expect(page).to have_no_button("RSVP going")

    metrics = page.evaluate_script(<<~JS)
      (() => {
        const column = document.querySelector(".event-show");
        const box = column.getBoundingClientRect();
        const hero = document.querySelector(".hero-photo").getBoundingClientRect();
        return {
          columnWidth: box.width,
          maxWidth: parseFloat(getComputedStyle(column).maxWidth),
          heroWidth: hero.width,
          leftGap: box.left,
          rightGap: hero.right - box.right,
        };
      })()
    JS
    expect(metrics["maxWidth"]).to eq(metrics["columnWidth"])
    expect(metrics["heroWidth"]).to be > metrics["columnWidth"]
    expect(metrics["leftGap"]).to be_within(2).of(metrics["rightGap"])
  end

  it "keeps host tools in Manage and records the host's choice without an identity form" do
    event = FactoryBot.create(:event)
    sign_in event.owner
    visit event_path(event)

    expect(page).to have_no_field("Name")
    expect(page).to have_no_link("Edit event")

    find("summary", text: "Manage").click
    expect(page).to have_link("Edit event", href: edit_event_path(event))
    expect(page).to have_link("Send invites")
    expect(page).to have_css("summary", text: "Copy guest emails")

    find("label.btn", text: "Maybe").click
    expect(page).to have_css(".going-count", text: "0 going")
    expect(page).to have_css(".other-rsvps", text: "1 maybe · 0 can’t come")
    find(".other-rsvps summary").click
    expect(page).to have_css(".attendee-name", text: "You")
  end

  it "asks before a host removes an attendee" do
    event = FactoryBot.create(:event)
    attendance = FactoryBot.create(:guest_attendance, event: event, attendee: FactoryBot.create(:guest, name: "Sam"))
    sign_in event.owner
    visit event_path(event)

    within(".attendee-row", text: "Sam") do
      dismiss_confirm { click_button "Remove" }
    end
    expect(Attendance.find_by(id: attendance.id)).to be_present

    within(".attendee-row", text: "Sam") do
      accept_confirm { click_button "Remove" }
    end
    expect(page).to have_no_css(".attendee-name", text: "Sam")
    expect(Attendance.find_by(id: attendance.id)).to be_nil
  end
end