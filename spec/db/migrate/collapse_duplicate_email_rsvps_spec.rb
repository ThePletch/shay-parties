require "rails_helper"
require Rails.root.join("db/migrate/20261224040000_collapse_duplicate_email_rsvps")

describe CollapseDuplicateEmailRsvps do
  let(:event) { FactoryBot.create(:event) }

  def collapse_duplicate_email_rsvps
    described_class.new.up
  end

  it "keeps a user RSVP over a guest RSVP with the same email and moves the guest's comments" do
    user = FactoryBot.create(:user, email: "maya@example.com")
    user_rsvp = FactoryBot.create(:attendance, event: event, attendee: user, rsvp_status: "No")
    guest = FactoryBot.create(:guest, email: "Maya@example.com")
    guest_rsvp = FactoryBot.create(:guest_attendance, event: event, attendee: guest, rsvp_status: "Yes")
    comment = FactoryBot.create(:comment, event: event, creator: guest, body: "See you there")

    collapse_duplicate_email_rsvps

    expect(Attendance.find_by(id: user_rsvp.id)).to eq user_rsvp
    expect(user_rsvp.reload.rsvp_status).to eq "No"
    expect(Attendance.find_by(id: guest_rsvp.id)).to be_nil
    expect(comment.reload.creator).to eq user
    expect(Guest.find_by(id: guest.id)).to be_nil
  end

  it "keeps a direct RSVP over a plus-one with the same email" do
    host = FactoryBot.create(:attendance, event: event)
    plus_one = FactoryBot.create(
      :guest_attendance,
      event: event,
      parent_attendance: host,
      attendee: FactoryBot.create(:guest, email: "maya@example.com"),
    )
    direct = FactoryBot.create(
      :guest_attendance,
      event: event,
      attendee: FactoryBot.create(:guest, email: "maya@example.com"),
    )

    collapse_duplicate_email_rsvps

    expect(Attendance.find_by(id: direct.id)).to eq direct
    expect(Attendance.find_by(id: plus_one.id)).to be_nil
    expect(host.reload.plus_ones).to be_empty
  end

  it "keeps the earliest RSVP when two direct guest RSVPs share an email" do
    earlier = FactoryBot.create(
      :guest_attendance,
      event: event,
      attendee: FactoryBot.create(:guest, email: "maya@example.com"),
      created_at: 2.days.ago,
    )
    later = FactoryBot.create(
      :guest_attendance,
      event: event,
      attendee: FactoryBot.create(:guest, email: "maya@example.com"),
      created_at: 1.day.ago,
    )

    collapse_duplicate_email_rsvps

    expect(Attendance.find_by(id: earlier.id)).to eq earlier
    expect(Attendance.find_by(id: later.id)).to be_nil
  end

  it "moves plus-ones from a discarded RSVP onto the kept RSVP" do
    kept = FactoryBot.create(
      :guest_attendance,
      event: event,
      attendee: FactoryBot.create(:guest, email: "maya@example.com"),
      created_at: 2.days.ago,
    )
    discarded = FactoryBot.create(
      :guest_attendance,
      event: event,
      attendee: FactoryBot.create(:guest, email: "maya@example.com"),
      created_at: 1.day.ago,
    )
    plus_one = FactoryBot.create(:guest_attendance, event: event, parent_attendance: discarded)

    collapse_duplicate_email_rsvps

    expect(Attendance.find_by(id: discarded.id)).to be_nil
    expect(plus_one.reload.parent_attendance).to eq kept
  end

  it "keeps the earliest plus-one when only plus-ones share an email" do
    host = FactoryBot.create(:attendance, event: event)
    earlier = FactoryBot.create(
      :guest_attendance,
      event: event,
      parent_attendance: host,
      attendee: FactoryBot.create(:guest, email: "maya@example.com"),
      created_at: 2.days.ago,
    )
    later_host = FactoryBot.create(:attendance, event: event)
    later = FactoryBot.create(
      :guest_attendance,
      event: event,
      parent_attendance: later_host,
      attendee: FactoryBot.create(:guest, email: "maya@example.com"),
      created_at: 1.day.ago,
    )

    collapse_duplicate_email_rsvps

    expect(Attendance.find_by(id: earlier.id)).to eq earlier
    expect(Attendance.find_by(id: later.id)).to be_nil
  end

  it "keeps the surviving RSVP's poll answer when both duplicates answered" do
    user = FactoryBot.create(:user, email: "maya@example.com")
    FactoryBot.create(:attendance, event: event, attendee: user)
    guest = FactoryBot.create(:guest, email: "maya@example.com")
    FactoryBot.create(:guest_attendance, event: event, attendee: guest)
    poll = FactoryBot.create(:poll, event: event)
    user_option = FactoryBot.create(:poll_option, poll: poll, choice: "Pizza")
    guest_option = FactoryBot.create(:poll_option, poll: poll, choice: "Salad")
    user_response = FactoryBot.create(:poll_response, poll: poll, poll_option: user_option, respondent: user)
    guest_response = FactoryBot.create(:poll_response, poll: poll, poll_option: guest_option, respondent: guest)

    collapse_duplicate_email_rsvps

    expect(user_response.reload.poll_option).to eq user_option
    expect(PollResponse.find_by(id: guest_response.id)).to be_nil
  end
end
