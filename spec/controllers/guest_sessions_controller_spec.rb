require "rails_helper"

describe GuestSessionsController do
  let(:event) { FactoryBot.create(:event) }

  describe "POST create" do
    it "emails a confirmation link for a matching guest RSVP" do
      guest = FactoryBot.create(:guest, email: "maya@example.com")
      FactoryBot.create(:guest_attendance, event: event, attendee: guest)
      ActionMailer::Base.deliveries.clear

      expect {
        post :create, params: {event_id: event.to_param, email: "Maya@example.com"}
      }.to change { ActionMailer::Base.deliveries.count }.by(1)

      expect(response).to redirect_to(event_path(event))
      expect(guest.reload.confirmation_sent_at).to be_present
    end

    it "does not reveal whether an email has an RSVP" do
      ActionMailer::Base.deliveries.clear

      expect {
        post :create, params: {event_id: event.to_param, email: "nobody@example.com"}
      }.not_to change { ActionMailer::Base.deliveries.count }

      expect(response).to redirect_to(event_path(event))
      expect(flash[:notice]).to eq I18n.t("guest.session.link_sent")
    end
  end

  describe "DELETE destroy" do
    it "forgets the guest on this browser" do
      attendance = FactoryBot.create(:guest_attendance, event: event)
      remember_guest(attendance)

      delete :destroy, params: {event_id: event.to_param}

      expect(response).to redirect_to(event_path(event))
      expect(response.cookies["guest_rsvp_#{event.id}"]).to be_nil
    end
  end
end
