require "rails_helper"

RSpec.describe "Event public URLs", type: :request do
  let(:event) { FactoryBot.create(:event, title: "Secret Garden Party") }

  describe "GET show" do
    it "renders the event for the title slug" do
      get event_path(event)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(event.title)
    end

    it "does not find the event by numeric id" do
      get "/en/events/#{event.id}"

      expect(response).to have_http_status(:not_found)
    end

    it "does not find an unknown slug" do
      get "/en/events/this-slug-does-not-exist"

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET ical" do
    it "returns the calendar for the title slug" do
      get ical_event_path(event)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("BEGIN:VCALENDAR")
      expect(response.body).to include(event.title)
    end

    it "does not find the calendar by numeric id" do
      get "/en/events/#{event.id}/ical"

      expect(response).to have_http_status(:not_found)
    end

    it "does not find an unknown slug" do
      get "/en/events/this-slug-does-not-exist/ical"

      expect(response).to have_http_status(:not_found)
    end
  end
end
