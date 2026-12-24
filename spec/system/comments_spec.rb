require "rails_helper"

RSpec.describe "comments", type: :system do
  it "aligns edit with delete and asks before deleting" do
    event = FactoryBot.create(:event)
    comment = FactoryBot.create(:comment, event: event, creator: event.owner, body: "See you there")
    sign_in event.owner
    visit event_path(event)

    alignment = page.evaluate_script(<<~JS)
      (() => {
        const edit = document.querySelector(".edit-button").getBoundingClientRect();
        const deletion = document.querySelector(".delete-button").getBoundingClientRect();
        return {
          editCenter: edit.top + edit.height / 2,
          deleteCenter: deletion.top + deletion.height / 2,
        };
      })()
    JS
    expect(alignment["deleteCenter"]).to be_within(0.5).of(alignment["editCenter"])

    dismiss_confirm { click_button "Delete" }
    expect(comment.reload.deleted_at).to be_nil

    accept_confirm { click_button "Delete" }
    expect(page).to have_text("[deleted]")
    expect(comment.reload).to be_deleted

    click_button "Undelete"
    expect(page).to have_text("See you there")
    expect(page).to have_text("Comment restored.")
    expect(comment.reload).not_to be_deleted
  end

  it "creates, replies to, and edits a comment" do
    event = FactoryBot.create(:event)
    sign_in event.owner
    visit event_path(event)

    expect(page).to have_no_css(".comment-form textarea")
    find(".comment-button").click
    within(".comment-form") do
      find("textarea").set("See you there")
      click_button "Submit"
    end

    expect(page).to have_text("See you there")
    comment = event.comments.find_by!(body: "See you there")

    find(".reply-button").click
    within(".reply-form") do
      find("textarea").set("I will bring snacks")
      click_button "Submit"
    end

    expect(page).to have_text("I will bring snacks")
    expect(comment.children.find_by(body: "I will bring snacks")).to be_present

    find(".edit-button", match: :first).click
    within("#comment-#{comment.id}-edit") do
      find("textarea").set("See you at 7")
      click_button "Submit"
    end

    expect(page).to have_text("See you at 7")
    expect(comment.reload.body).to eq "See you at 7"
  end

  it "cancels comment, reply, and edit forms" do
    event = FactoryBot.create(:event)
    comment = FactoryBot.create(:comment, event: event, creator: event.owner, body: "See you there")
    sign_in event.owner
    visit event_path(event)

    find(".comment-button").click
    expect(page).to have_css(".comment-form textarea")
    find(".cancel-comment").click
    expect(page).to have_no_css(".comment-form textarea")
    expect(page).to have_css(".comment-button")

    find(".reply-button").click
    expect(page).to have_css(".reply-form textarea")
    find(".cancel-reply").click
    expect(page).to have_no_css(".reply-form textarea")
    expect(page).to have_css(".reply-button")

    find(".edit-button").click
    expect(page).to have_css("#comment-#{comment.id}-edit textarea")
    expect(page).to have_no_css("#comment-#{comment.id}-body")
    find(".cancel-edit").click
    expect(page).to have_css("#comment-#{comment.id}-body", text: "See you there")
    expect(page).to have_css(".edit-button")
  end
end
