require 'rails_helper'

describe Attendance do

  it "accepts a valid rsvp status" do
    rsvp = FactoryBot.build(:attendance, rsvp_status: 'Yes')

    expect(rsvp).to be_valid
  end

  it "rejects invalid rsvp statuses" do
    rsvp = FactoryBot.build(:attendance, rsvp_status: "i'll let you know 20 minutes before if five of us are coming")

    expect(rsvp).not_to be_valid
  end

  it "allows creating attendances for users" do
    user = FactoryBot.create(:user)
    rsvp = FactoryBot.build(:attendance, attendee: user)

    expect(rsvp).to be_valid
  end

  it "allows creating attendances for guests" do
    guest = FactoryBot.create(:guest)
    rsvp = FactoryBot.build(:attendance, attendee: guest)

    expect(rsvp).to be_valid
    expect(rsvp.attendee).to be_a Guest
  end

  it "allows creating plus ones" do
    attendance = FactoryBot.create(:attendance)
    plus_one = FactoryBot.build(:guest_attendance, parent_attendance: attendance, event: attendance.event)

    expect(plus_one).to be_valid
  end

  it "rejects plus ones that are for a different event" do
    attendance = FactoryBot.create(:attendance)
    attendance_for_a_different_event = FactoryBot.build(:guest_attendance, parent_attendance: attendance)

    expect(attendance_for_a_different_event).not_to be_valid
  end

  it "does not allow plus ones beyond event limit" do
    event = FactoryBot.create(:event, plus_one_max: 1)
    attendance = FactoryBot.build(:attendance, event: event, plus_ones: [FactoryBot.build(:guest_attendance, event: event)])
    expect(attendance).to be_valid
    attendance.save!

    beyond_limit_attendance = FactoryBot.build(:attendance, event: event, plus_ones: [
      FactoryBot.build(:guest_attendance, event: event),
      FactoryBot.build(:guest_attendance, event: event, parent_attendance: attendance),
    ])
    expect(beyond_limit_attendance).not_to be_valid
  end

  it "allows replacing a plus one in the same update when at the limit" do
    event = FactoryBot.create(:event, plus_one_max: 1)
    attendance = FactoryBot.create(:attendance, event: event)
    existing = FactoryBot.create(:guest_attendance, parent_attendance: attendance, event: event)
    attendance.reload

    result = attendance.update(
      plus_ones_attributes: {
        "0" => { id: existing.id, _destroy: "1" },
        "1" => {
          event_id: event.id,
          rsvp_status: "Yes",
          attendee_type: "Guest",
          attendee_attributes: { name: "New Plus One", email: "new-plus-one@example.com" },
        },
      }
    )

    expect(result).to be true
    expect(attendance.reload.plus_ones.count).to eq 1
    expect(attendance.plus_ones.first.attendee.name).to eq "New Plus One"
    expect(Attendance.find_by(id: existing.id)).to be_nil
  end

  it "rejects plus ones for events with plus-ones disabled" do
    event = FactoryBot.create(:event, plus_one_max: 0)
    attendance = FactoryBot.build(:attendance, event: event, plus_ones: [FactoryBot.create(:guest_attendance, event: event)])
    expect(attendance).not_to be_valid
  end

  it "still accepts an RSVP change after plus-ones are turned off" do
    attendance = FactoryBot.create(:attendance, rsvp_status: "Yes")
    FactoryBot.create(:guest_attendance, parent_attendance: attendance, event: attendance.event)
    attendance.event.update!(plus_one_max: 0)

    expect(attendance.update(rsvp_status: "Maybe")).to be true
    expect(attendance.reload.rsvp_status).to eq "Maybe"
    expect(attendance.plus_ones.count).to eq 1
  end

  it "rejects a new plus one after plus-ones are turned off" do
    attendance = FactoryBot.create(:attendance)
    attendance.event.update!(plus_one_max: 0)

    result = attendance.update(
      plus_ones_attributes: {
        "0" => {
          event_id: attendance.event.id,
          rsvp_status: "Yes",
          attendee_type: "Guest",
          attendee_attributes: { name: "Sam", email: "sam@example.com" },
        },
      }
    )

    expect(result).to be false
    expect(attendance.reload.plus_ones).to be_empty
  end

  describe ".claim_guest_rsvp!" do
    let(:event) { FactoryBot.create(:event) }
    let(:user) { FactoryBot.create(:user, email: "maya@example.com") }

    it "moves a guest RSVP with the user's email to the user, along with its comments and poll answers" do
      guest = FactoryBot.create(:guest, email: "Maya@example.com")
      attendance = FactoryBot.create(:guest_attendance, event: event, attendee: guest, rsvp_status: "Maybe")
      plus_one = FactoryBot.create(:guest_attendance, event: event, parent_attendance: attendance)
      comment = FactoryBot.create(:comment, event: event, creator: guest)
      reply = FactoryBot.create(:comment, event: event, creator: event.owner, editor: guest)
      poll = FactoryBot.create(:poll, event: event)
      poll_response = FactoryBot.create(:poll_response, poll: poll, respondent: guest)

      claimed = Attendance.claim_guest_rsvp!(event: event, user: user)

      expect(claimed).to eq attendance
      expect(attendance.reload.attendee).to eq user
      expect(plus_one.reload.parent_attendance).to eq attendance
      expect(comment.reload.creator).to eq user
      expect(reply.reload.editor).to eq user
      expect(poll_response.reload.respondent).to eq user
      expect(Guest.find_by(id: guest.id)).to be_nil
    end

    it "graduates a plus-one with the user's email to an individual RSVP" do
      host_attendance = FactoryBot.create(:attendance, event: event)
      guest = FactoryBot.create(:guest, email: user.email)
      plus_one = FactoryBot.create(:guest_attendance, event: event, parent_attendance: host_attendance, attendee: guest)

      claimed = Attendance.claim_guest_rsvp!(event: event, user: user)

      expect(claimed).to eq plus_one
      expect(plus_one.reload.attendee).to eq user
      expect(plus_one.parent_attendance).to be_nil
      expect(host_attendance.reload.plus_ones).to be_empty
    end

    it "prefers the guest's own RSVP over a plus-one with the same email" do
      host_attendance = FactoryBot.create(:attendance, event: event)
      plus_one = FactoryBot.create(:guest_attendance, event: event, parent_attendance: host_attendance, attendee: FactoryBot.create(:guest, email: user.email))
      own_rsvp = FactoryBot.create(:guest_attendance, event: event, attendee: FactoryBot.create(:guest, email: user.email))

      expect(Attendance.claim_guest_rsvp!(event: event, user: user)).to eq own_rsvp
      expect(plus_one.reload.parent_attendance).to eq host_attendance
    end

    it "keeps a guest who still has an RSVP for another event" do
      guest = FactoryBot.create(:guest, email: user.email)
      FactoryBot.create(:guest_attendance, event: event, attendee: guest)
      other_attendance = FactoryBot.create(:guest_attendance, attendee: guest)

      Attendance.claim_guest_rsvp!(event: event, user: user)

      expect(other_attendance.reload.attendee).to eq guest
    end

    it "leaves guest RSVPs alone when the user's email is unconfirmed" do
      unconfirmed_user = FactoryBot.create(:user, :unconfirmed, email: "sam@example.com")
      attendance = FactoryBot.create(:guest_attendance, event: event, attendee: FactoryBot.create(:guest, email: "sam@example.com"))

      expect(Attendance.claim_guest_rsvp!(event: event, user: unconfirmed_user)).to be_nil
      expect(attendance.reload.attendee).to be_a Guest
    end

    it "does nothing when the user already has an RSVP for the event" do
      FactoryBot.create(:attendance, event: event, attendee: user)
      guest_attendance = FactoryBot.create(:guest_attendance, event: event, attendee: FactoryBot.create(:guest, email: user.email))

      expect(Attendance.claim_guest_rsvp!(event: event, user: user)).to be_nil
      expect(guest_attendance.reload.attendee).to be_a Guest
    end
  end

  it "deletes poll responses for its event when destroyed" do
    user = FactoryBot.create(:user)
    rsvp = FactoryBot.create(:attendance, attendee: user)
    poll = FactoryBot.create(:poll, event: rsvp.event)
    response = FactoryBot.create(:poll_response, poll: poll, respondent: user)

    rsvp.destroy!

    expect(PollResponse.find_by(id: response.id)).to be_nil
  end
end
