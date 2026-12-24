require "rails_helper"

describe GuestConfirmationsController do
  let(:event) { FactoryBot.create(:event) }
  let(:guest) { FactoryBot.create(:guest, email: "maya@example.com", confirmation_sent_at: Time.current) }
  let(:attendance) { FactoryBot.create(:guest_attendance, event: event, attendee: guest, rsvp_status: "Maybe") }

  def token_for(change: nil)
    guest.confirmation_token(attendance: attendance, change: change)
  end

  describe "GET show" do
    it "shows a confirm button without changing the RSVP" do
      get :show, params: {event_id: event.to_param, token: token_for(change: {"rsvp_status" => "Yes"})}

      expect(response).to have_http_status(:ok)
      expect(attendance.reload.rsvp_status).to eq "Maybe"
    end

    it "rejects an expired or reused token" do
      token = token_for
      guest.update!(confirmation_sent_at: nil)

      get :show, params: {event_id: event.to_param, token: token}

      expect(response).to redirect_to(event_path(event))
    end
  end

  describe "PATCH update" do
    it "applies the requested change, confirms the email, and remembers the guest" do
      patch :update, params: {
        event_id: event.to_param,
        token: token_for(change: {"rsvp_status" => "Yes", "name" => "Maya Chen"}),
      }

      expect(attendance.reload.rsvp_status).to eq "Yes"
      expect(guest.reload.name).to eq "Maya Chen"
      expect(guest.email_confirmed_at).to be_present
      expect(guest.confirmation_sent_at).to be_nil
      expect(response).to redirect_to(event_path(event))
    end

    it "graduates a plus-one to an individual RSVP" do
      host = FactoryBot.create(:attendance, event: event)
      attendance.update!(parent_attendance: host)

      patch :update, params: {event_id: event.to_param, token: token_for(change: {"rsvp_status" => "Yes"})}

      expect(attendance.reload.parent_attendance).to be_nil
      expect(attendance.rsvp_status).to eq "Yes"
    end
  end
end
