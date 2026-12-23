require "rails_helper"

RSpec.describe "Event public URLs", type: :request do
  let(:event) { FactoryBot.create(:event, title: "Secret Garden Party") }

  describe "GET show" do
    it "renders the event for the public token" do
      get event_path(event)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(event.title)
    end

    it "does not render the event for a numeric id" do
      get "/en/events/#{event.id}"

      expect(response).to redirect_to(event_path(event))
      expect(response.body).not_to include(event.title)
    end

    it "does not render the event for a title slug" do
      get "/en/events/#{event.slug}"

      expect(response).to redirect_to(event_path(event))
      expect(response.body).not_to include(event.title)
    end

    it "does not find an unknown token" do
      get "/en/events/this-token-does-not-exist"

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET ical" do
    it "returns the calendar for the public token" do
      get ical_event_path(event)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("BEGIN:VCALENDAR")
      expect(response.body).to include(event.title)
    end

    it "does not return the calendar for a numeric id" do
      get "/en/events/#{event.id}/ical"

      expect(response).to redirect_to(ical_event_path(event))
      expect(response.body).not_to include("BEGIN:VCALENDAR")
    end

    it "does not return the calendar for a title slug" do
      get "/en/events/#{event.slug}/ical"

      expect(response).to redirect_to(ical_event_path(event))
      expect(response.body).not_to include("BEGIN:VCALENDAR")
    end

    it "does not find an unknown token" do
      get "/en/events/this-token-does-not-exist/ical"

      expect(response).to have_http_status(:not_found)
    end
  end
end
